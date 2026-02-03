"""PyTorch models for lactate level prediction from swipes.

This module implements two components:

* :class:`SwipeEncoder` converts an individual swipe time series into a
  fixed-size embedding using an LSTM.
* :class:`SwipeSessionModel` consumes multiple swipes, pools their embeddings and
  predicts the lactate level of the session.
"""

from __future__ import annotations

from typing import Sequence

import torch
from torch import nn

from swipe_dataset import pad_swipe_time_series


class SwipeEncoder(nn.Module):
    """Encode a single swipe with an LSTM."""

    def __init__(
        self,
        input_size: int,
        hidden_size: int,
        *,
        bidirectional: bool = False,
        dropout: float = 0.2,
    ):
        super().__init__()
        # LSTM processes the time sequence. ``batch_first`` makes input of
        # shape ``(batch, time, features)`` convenient. ``dropout`` is applied
        # to the LSTM outputs to regularize the model.
        self.num_directions = 2 if bidirectional else 1
        self.lstm = nn.LSTM(
            input_size,
            hidden_size,
            batch_first=True,
            bidirectional=bidirectional,
        )
        self.dropout = nn.Dropout(dropout)

    def forward(self, padded: torch.Tensor, mask: torch.BoolTensor) -> torch.Tensor:
        """Encode the provided swipes."""

        lengths = mask.sum(dim=1).cpu()
        packed = nn.utils.rnn.pack_padded_sequence(
            padded, lengths, batch_first=True, enforce_sorted=False
        )
        _, (h_n, _) = self.lstm(packed)
        h_last = h_n[-self.num_directions:]
        embedding = h_last.transpose(0, 1).reshape(padded.size(0), -1)
        return self.dropout(embedding)


class SwipeSessionModel(nn.Module):
    """Model that predicts lactate level from a handful of swipes."""

    def __init__(
        self,
        feature_size: int,
        swipe_hidden_size: int = 128,
        session_hidden_size: int = 128,
        dropout: float = 0.2,
        *,
        bidirectional: bool = False,
        scalar_size: int = 0,
        lactate_thresholds: Sequence[float] | None = None,
        device: torch.device | str = "cpu",
    ) -> None:
        super().__init__()
        self.num_directions = 2 if bidirectional else 1
        emb_size = swipe_hidden_size * self.num_directions
        self.scalar_size = scalar_size
        
        if lactate_thresholds is None:
            self.lactate_thresholds = [2.0, 10.0]
        else:
            self.lactate_thresholds = sorted(lactate_thresholds)
        num_classes = len(self.lactate_thresholds) + 1
        self.num_classes = num_classes
        self.swipe_encoder = SwipeEncoder(
            feature_size,
            swipe_hidden_size,
            bidirectional=bidirectional,
            dropout=dropout,
        )
        self.swipe_attn = nn.Linear(emb_size, 1)
        if self.scalar_size > 0:
            self.scalar_proj = nn.Linear(self.scalar_size, emb_size)
            mlp_in = emb_size * 2
        else:
            self.scalar_proj = None
            mlp_in = emb_size

        self.mlp = nn.Sequential(
            nn.Linear(mlp_in, session_hidden_size),
            nn.ReLU(),
            nn.Linear(session_hidden_size, num_classes),
        )
        self.device = torch.device(device)
        self.to(self.device)

    def forward(
        self,
        swipes: Sequence[Sequence[torch.Tensor]] | Sequence[torch.Tensor],
        swipe_scalars: Sequence[Sequence[torch.Tensor]] | Sequence[torch.Tensor] | None = None,
    ) -> torch.Tensor:
        """Compute logits for one or multiple swipe sessions."""

        # Allow callers to pass either a single session or a batch of sessions
        # to this method.
        if isinstance(swipes[0], torch.Tensor):
            batch = [swipes] 
            scalar_batch = [swipe_scalars] if swipe_scalars is not None else [None]
        else:
            batch = swipes
            if swipe_scalars is None:
                scalar_batch = [None] * len(batch)
            else:
                scalar_batch = swipe_scalars 

        # ``batch`` and ``scalar_batch`` now have one entry per session.
        all_swipes: list[torch.Tensor] = []
        all_scalars: list[torch.Tensor] = []
        sizes: list[int] = []
        for sess_swipes, sess_scalars in zip(batch, scalar_batch):
            all_swipes.extend(sess_swipes)
            sizes.append(len(sess_swipes))
            if self.scalar_size > 0:
                if sess_scalars is None:
                    raise ValueError("swipe scalars required when scalar_size > 0")
                if len(sess_scalars) != len(sess_swipes):
                    raise ValueError("number of scalars must match number of swipes")
                all_scalars.extend(sess_scalars)

        # Encode every swipe in the batch in one go.
        padded, mask = pad_swipe_time_series(all_swipes)
        padded = padded.to(self.device)
        mask = mask.to(self.device)
        swipe_embs = self.swipe_encoder(padded, mask)

        # Group encoded swipes back into their respective sessions
        max_swipes = max(sizes)
        emb_size = swipe_embs.size(1)
        device = swipe_embs.device
        padded_embs = swipe_embs.new_zeros(len(batch), max_swipes, emb_size)
        swipe_mask = torch.zeros(len(batch), max_swipes, dtype=torch.bool, device=device)
        if self.scalar_size > 0:
            scalar_tensor = swipe_embs.new_zeros(len(batch), max_swipes, self.scalar_size)
        idx = 0
        for i, size in enumerate(sizes):
            padded_embs[i, :size] = swipe_embs[idx : idx + size]
            swipe_mask[i, :size] = True
            if self.scalar_size > 0:
                scalar_vals = torch.stack(all_scalars[idx : idx + size]).to(device)
                scalar_tensor[i, :size] = scalar_vals
            idx += size

        # Attention pooling across the individual swipe embeddings for each
        # session.
        swipe_scores = self.swipe_attn(padded_embs).squeeze(-1)
        swipe_scores = swipe_scores.masked_fill(~swipe_mask, float("-inf"))
        swipe_weights = torch.softmax(swipe_scores, dim=1)
        session_emb = torch.sum(padded_embs * swipe_weights.unsqueeze(-1), dim=1)
        if self.scalar_size > 0:
            scalar_emb = torch.sum(
                scalar_tensor * swipe_weights.unsqueeze(-1), dim=1
            )
            scalar_emb = self.scalar_proj(scalar_emb)
            session_emb = torch.cat([session_emb, scalar_emb], dim=1)

        logits = self.mlp(session_emb)

        # If a single session was provided, remove the batch dimension for
        # backwards compatibility with existing code and tests.
        if isinstance(swipes[0], torch.Tensor):
            return logits.squeeze(0)
        return logits


__all__ = ["SwipeEncoder", "SwipeSessionModel"]
