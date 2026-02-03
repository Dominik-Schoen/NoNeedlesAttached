# No Needles Attached Supplementary Material
This folder contains the supplementary material for the CHI submission *"No Needles Attached: Inferring Energy Metabolism Zones and Lactate Accumulation from Touchscreen Input"*.

# Data
The **/data** folder contains the raw data of the data collection study. It contains three files **all_task.tsv**, **all_imu.tsv**, and **all_touchscreen.tsv**. Like the name suggests, the first file contains tracing task-related data, while the other two log the IMU and touchscreen data, respectively. To match the three files, use *participant_id*, *swipe_id*, and *file_id* to match the respective entries. *Participant_id* is used to determine the participant. *File_id* is a unique identifier for the session, while *swipe_id* is a unique swipe identifier. Since the IMU and touchscreen file contain continuous logging, it’s best to iterate over **all_task.tsv** and crawl the other files respectively.

### all_task.tsv
*trial_id*: The ID of the trace task used. See the paper's appendix.
*trial_x*: The X coordinate of the tracing task's start point.
*trial_y*: The Y coordinate of the tracing task's start point.
*trial_diameter*: The radius of the tracing task's start point to show a visual cue.
*touch_x*: The X coordinate of the participant's first touch contact when reaching for the start point.
*touch_y*: The Y coordinate of the participant's first touch contact when reaching for the start point.
*dx*: The X offset between touch_X and trial_X.
*dy*: The Y offset between touch_Y and trial_Y.
*dist*: The Euclidean distance between the tracing task's start point and touch point.
*cognitive_reactiontime_ms*: The reaction time between the appearance of the start point and the participant lifting the thumb to reach for it. 
*finger_traveltime_ms*: The time needed to reach the start point.
*participant_id*: Participant identification.
*perceived_exertion*: Registered BORG exertion of the previous training or current strain. Not used in the study.
*blood_lactate*: The recorded lactate level.
*training_type*: Training type the participant did prior to recording. Not used in the study.
*recording_phase*: Determines the pre-, inter-, or after-exercise recording.
*swipe_id*: Swipe identifier. This is not a true identifier and should be used in conjunction with file_id to filter for the right swipe.
*file_id*: Session identifier.

### all_imu.tsv
*participantId*: The participant identifier.
*swipeId*: The swipe identifier.
*t_us*: Timestamp to assess samplerate.
*ax*: Accelerometer X.
*ay*: Accelerometer Y.
*az*: Accelerometer Z.
*gx*: Gyroscope X.
*gy*: Gyroscope Y.
*gz*: Gyroscope Z.
*file_id*: Session identifier.

### all_touchscreen.tsv
*participantId*: Participant identifier.
*swipeId*: Swipe identifier.
*t_us*: Timestamp to assess samplerate.
*x*: X coordinate of the touch point.
*y*: Y coordinate of the touch point.
*phase*: Identifies the begin, move, and end phases of a swipe.
*force*: The applied pressure to the screen.
*norm*: The normalized pressure to the screen.
*coalesced*: Signals a coalesced data point of the touchscreen or OS. Was filtered out in the study.
*predicted*: Signals a predicted data point of the touchscreen or OS. Was filtered out in the study.
*ax*: Accelerometer X.
*ay*: Accelerometer Y.
*az*: Accelerometer Z.
*gx*: Gyroscope X.
*gy*: Gyroscope Y.
*gz*: Gyroscope Z.
*file_id*: Session identifier.
*distance_to_path*: Shortest Euclidean distance between the current touch point and the task.

# Source
The **/source** folder contains the source files for the app and the models. The app was developed using flutter. To run the application, please refere to the flutter documentations.


## Cite the work

```bash
Dominik Schön, Uwe Gropengießer, Max Mühlhäuser, and Florian Müller.
2025. No Needles Attached? Inferring Energy Metabolism Zones and Lactate Accumulation from Touchscreen Input. The Augmented Humans International Conference 2026, March 16--19, 2026, Okinawa, Japan. https://doi.org/10.1145/3795011.3795043
```