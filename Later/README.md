# Months that wait for their update

Each month of Plus is a real App Store update with one photo frame and ten photo ideas. What waits here isn't in the app: no project file includes this folder. The soonest is first in `Core/Later.swift`. Keep at least two waiting; `scripts/preflight.sh` checks.

To bring out the next one, for example Velvet:

1. Move `Core/Velvet.swift` to `../Core/Months/` and `Shared/VelvetFrame.swift` to `../Shared/Frames/`.
2. Take `.velvet` out of `Core/Later.swift` and put it first in `Monthly.sets` in `../Core/Monthly.swift`.
3. Add `case "velvet": draw = { $0.velvet() }` to `../Shared/FrameView.swift`. `testEveryFrameIsDrawn` fails without it.
4. Run `python3 scripts/translations.py sort`, which moves its translations along.
5. Write and draw a new month here, so two are always waiting.

The name sent with a photo (`frame:`) never changes. Someone with an older version sees the photo without its frame.
