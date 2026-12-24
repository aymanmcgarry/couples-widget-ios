# Real-iPhone test

Nothing here can be proven in a simulator. Two iPhones, two different Apple accounts, both on iOS 26 or newer.

**First, before anything else is polished: does sharing work, how fast, and is it free?**

| Test | Write down |
| --- | --- |
| Invite, install, tap the link, join | Does the app open on "sent you a photo"? With the app closed? Already open? |
| Send 10 photos over a day, the other phone locked | Minutes until the alert, and until the widget changes |
| The same with notifications turned off | Minutes until the widget changes |
| The same after swiping the app closed | Minutes until the widget changes |
| CloudKit Console, after a day | Storage and requests, and that nothing is billed |

Stop and rethink if the widget usually takes longer than an hour, or if anything costs money.

**Then, on both phones and an iPad**

- Tap the same link twice, and from a third account.
- Airplane mode while sending. Full iCloud storage. Signed out of iCloud.
- Camera, photo and notification permission refused, one at a time.
- Selfies are not mirrored wrongly. Photos taken sideways are upright, also on an iPad held sideways.
- Delete a photo on one phone. Stop sharing from each side. Block, then try a new link.
- Sensitive Content Warning on: a flagged photo stays covered and off the widget.
- Plus bought on one phone turns on the other. Restore on a second device. Cancel, and wait for the end date.
- An iPad on the same Apple account joins the couple by itself.
- All widgets: small, wide, large, Lock Screen, in the clear and tinted looks. No prices anywhere.
- Largest text size. VoiceOver through invite, send and report.

**Last, on the TestFlight build:** the CloudKit part again, step 7 of `icloud-setup.md`. A build run from Xcode uses Development, so it can pass while Production is broken.
