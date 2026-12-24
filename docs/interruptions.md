# When something gets in the way

Nothing a person made may be lost. "Phone" means only a real iPhone can prove it (`iphone-test.md`).

| What happens | What the app does | Proved by |
| --- | --- | --- |
| No internet | The photo is saved, waits, and sends itself in order. The main screen says so | `testNoSignalThenSendsItselfInOrder`, `testProblems` |
| Sharing stops while a photo is waiting | The photo stays in the sender's album | `testStopSharing` |
| App closed halfway through a photo | The photo and words are there next time | `testDraftSurvivesClosing`, `testClosingTheAppKeepsAnUnfinishedPhoto` |
| Phone call with the camera open, or while sending | iOS pauses the camera and brings it back. Sending goes on, or starts again at the next opening | Phone |
| Camera, photos or alerts turned off later | A page or message says what is off and opens Settings. A photo can still be picked | `testProblems` for the camera. The others: phone |
| Signed out of iCloud | A page explains. Photos already on the phone stay, and new ones wait | `testProblems`. Signing out while sharing: phone |
| iCloud full | Photos wait. The message says whose iCloud is full: it is always that of whoever sent the invite | Phone |
| Phone full | A message says it couldn't be saved. The file from before stays whole | `testDamagedFileFallsBackToTheLastGoodOne`. A full phone: phone |
| Plus ends | Older photos close but stay, and can still be copied out. Widgets go back to the latest photo | `testExpiryLocksAgain`, `testPlusEndingChangesTheWidgetOnTime`, `testExportHasEverythingAndIsFree` |
| The app is updated | The old file is opened, kept once as a spare, and iCloud is looked through again | `testFilesFromEveryVersionStillOpen` |
| Partners on different versions | Older apps skip what they don't know, and catch up after updating | `testAnUpdateFetchesAgainWithoutDoublesOrLosses`, `testAFrameFromANewerVersionIsHarmless` |
| A video, a very large photo or a broken file is picked | A message, and the camera stays open | Phone |
