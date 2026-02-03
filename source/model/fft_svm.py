"""Support vector machine model for swipe session classification.

This module provides a light-weight wrapper around scikit-learn's SVM
classifier. Swipe time series are converted into fixed-sized feature vectors
by estimating power spectral density (PSD) with Welch's method and aggregating
the spectrum into a fixed number of frequency bands per feature dimension.
Per-swipe scalar features are averaged and appended to the spectral
representation.

The resulting vector can be fed into an SVM for lactate level prediction.
"""

from __future__ import annotations

from typing import Sequence, Iterable

import numpy as np
import torch
from sklearn.svm import SVC


def session_fft_features(
    swipes: Sequence["torch.Tensor"],
    scalars: Sequence["torch.Tensor"] | None = None,
    *,
    num_coeffs: int = 10,
) -> np.ndarray:
    """Convert a session of swipes into a fixed-size feature vector."""

    if not swipes:
        return np.zeros(0, dtype=np.float32)

    def _welch_bandpowers(x: np.ndarray, *, num_bands: int, nperseg: int | None = None, nfft: int = 256) -> np.ndarray:
        """Compute Welch PSD bandpowers for a 1D signal."""

        x = np.asarray(x, dtype=np.float64)
        T = x.shape[0]
        if T <= 1:
            return np.zeros(num_bands, dtype=np.float64)

        if nperseg is None:
            nperseg = min(256, T)
        nperseg = max(8, int(nperseg))
        noverlap = nperseg // 2
        step = max(1, nperseg - noverlap)

        win = np.hanning(nperseg)
        # Normalization factor to obtain PSD density units per sample, fs=1
        scale = 1.0 / np.sum(win ** 2)

        
        nfft = max(nfft, nperseg)
        df = 1.0 / nfft  # frequency resolution with fs=1

        # Indices for segment starts
        starts = range(0, max(1, T - nperseg + 1), step)
        psd_accum = None
        nseg = 0
        for s in starts:
            seg = x[s : s + nperseg]
            if seg.shape[0] < nperseg:
                # Zero-pad last segment if needed to maintain window length
                pad = np.zeros(nperseg, dtype=seg.dtype)
                pad[: seg.shape[0]] = seg
                seg = pad
            seg = seg - np.mean(seg)
            segw = seg * win
            X = np.fft.rfft(segw, n=nfft)
            Pxx = (np.abs(X) ** 2) * scale
            if Pxx.shape[0] > 2:
                Pxx[1:-1] *= 2.0
            if psd_accum is None:
                psd_accum = Pxx
            else:
                psd_accum += Pxx
            nseg += 1

        if nseg == 0 or psd_accum is None:
            return np.zeros(num_bands, dtype=np.float64)
        psd = psd_accum / nseg

        nyq = 0.5
        edges = np.linspace(0.0, nyq, num_bands + 1)
        freqs = np.fft.rfftfreq(nfft, d=1.0)

        band_powers = np.zeros(num_bands, dtype=np.float64)
        for b in range(num_bands):
            lo, hi = edges[b], edges[b + 1]
            mask = (freqs >= lo) & (freqs < hi) if b < num_bands - 1 else (freqs >= lo) & (freqs <= hi)
            if np.any(mask):
                band_powers[b] = float(np.sum(psd[mask]) * df)
            else:
                band_powers[b] = 0.0

        # Dynamic range compression for stability
        return np.log1p(band_powers)

    # Compute Welch bandpowers per feature dimension and average across swipes
    band_vectors: list[np.ndarray] = []
    for ts in swipes:
        arr = ts.detach().cpu().numpy() if hasattr(ts, "detach") else np.asarray(ts)
        if arr.ndim != 2 or arr.shape[0] == 0:
            continue
        T, F = arr.shape
        per_feat = [
            _welch_bandpowers(arr[:, j], num_bands=num_coeffs)
            for j in range(F)
        ]
        band_vectors.append(np.concatenate(per_feat, axis=0))

    if not band_vectors:
        features = np.zeros(0, dtype=np.float64)
    else:
        features = np.mean(band_vectors, axis=0)

    if scalars:
        sc_list = [
            sc.detach().cpu().numpy() if hasattr(sc, "detach") else np.asarray(sc)
            for sc in scalars
        ]
        scalar_vec = np.mean(np.stack(sc_list, axis=0), axis=0)
        features = np.concatenate([features, scalar_vec])

    return features.astype(np.float32)


class SwipeFftSVM:
    """Simple SVM classifier operating on Welch-PSD band features."""

    def __init__(self, *, num_coeffs: int = 10, **svc_kwargs) -> None:
        self.num_coeffs = num_coeffs
        if "kernel" not in svc_kwargs:
            svc_kwargs["kernel"] = "linear"
        svc_kwargs["probability"] = True
        self.svm = SVC(**svc_kwargs)

    def _prepare(self, swipes: Sequence["torch.Tensor"], scalars: Sequence["torch.Tensor"] | None) -> np.ndarray:
        return session_fft_features(swipes, scalars, num_coeffs=self.num_coeffs)

    def fit(
        self,
        sessions: Sequence[tuple[Sequence["torch.Tensor"], Sequence["torch.Tensor"] | None]],
        labels: Sequence[int],
    ) -> "SwipeFftSVM":
        """Fit the SVM on the provided sessions."""

        feats = [self._prepare(sw, sc) for sw, sc in sessions]
        X = np.stack(feats, axis=0)
        y = np.asarray(labels)
        self.svm.fit(X, y)
        return self

    def predict(
        self,
        sessions: Sequence[tuple[Sequence["torch.Tensor"], Sequence["torch.Tensor"] | None]],
    ) -> np.ndarray:
        """Predict class labels for ``sessions``."""

        feats = [self._prepare(sw, sc) for sw, sc in sessions]
        X = np.stack(feats, axis=0)
        return self.svm.predict(X)

    def feature_weights(self) -> np.ndarray:
        """Return the coefficient matrix of the trained SVM."""

        coef = getattr(self.svm, "coef_", None)
        if coef is None:
            raise RuntimeError("SVM classifier has not been fitted yet")
        return coef

    def print_feature_ranking(
        self, feature_names: Sequence[str] | None = None
    ) -> None:
        """Print the weights of the SVM ranked by importance."""

        coef = self.feature_weights()
        if coef.ndim == 1:
            coef = coef[np.newaxis, :]

        mean_abs = np.mean(np.abs(coef), axis=0)
        ranking = np.argsort(-mean_abs)

        for rank, idx in enumerate(ranking, start=1):
            # Guard against mismatched feature_names length
            name = (
                feature_names[idx]
                if feature_names and idx < len(feature_names)
                else f"f{idx}"
            )
            weights = ", ".join(f"{w:.4f}" for w in coef[:, idx])
            print(f"{rank}. {name}: weights [{weights}]")
