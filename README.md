# Couples photo widget (iPhone and iPad)

Send a photo and it shows up on your partner's Home Screen. Theirs shows up on yours. Every photo shows the time where they are.

No server, account, ads, tracking or outside packages. Photos go through the two people's own iCloud.

## Where things are

| Folder | What |
| --- | --- |
| `Core/` | The rules: merging changes, clearing iCloud, Plus, blocking, what a widget shows. No Apple-only code, so it is tested anywhere. |
| `Shared/` | iCloud sharing (`LiveCloud.swift`), photo shrinking, colors and the two drawn faces. Used by the app and the widgets. |
| `App/` | Every screen. `RootView` picks the screen, `AppModel` holds the state. |
| `Later/` | The frames and photo ideas of the next monthly updates. Not in the app; its README says how to bring one out. |
| `Translations/` | Ten languages. Not in the released app yet: `translated.yml` adds them. After changing any text, run `python3 scripts/translations.py`. |
| `Widget/` | Home Screen and Lock Screen widgets. |
| `Demo/` | A pretend iCloud and sample photos for the simulator. Never in a release build; `scripts/check.sh` checks. |
| `design/` | The approved screens and the scripts that draw them. `export_art.js` writes the faces and the icon. |
| `docs/` | iCloud setup, the real-iPhone test, and notes for Apple's reviewer. |

## Build and test

- Rules: `swift test` (on Linux: `docker run --rm -v $PWD:/w -w /w swift:6.1-noble swift test`).
- Missing tests: `python3 scripts/break_lines.py` breaks one line of `Core/` at a time and prints each break no test noticed.
- After changing a screen: `python3 scripts/screens.py results` takes over the list of texts that the walkthrough compares each screen with.
- App: on a Mac with Xcode 26, `brew install xcodegen && xcodegen`, then open `Sill.xcodeproj`.
- Every screen in the simulator: start with `-demo together` (see `Demo/DemoCloud.swift` for the others).
- Mac check: run the "Check" action, or change `ci/mac-run.txt` and push. Results land on a branch named after the device, such as `check-iphone-17`.

## Rules

- Alerts listen to the two `Arrival` record types only, so clearing old photos never sends one.
- Never claim the widget updates instantly. Apple doesn't promise when.
- Report, Block, Stop sharing and Contact stay one tap from where they're needed. A report sends only that photo, its words, the reason and iCloud's codes for the two people.
- Photos flagged by Apple's on-device check stay covered and never reach a widget. Never send off the device whether a photo was flagged.
- Widgets never show a price, an ad or an upgrade message, and neither do their descriptions.
- Release builds are made in Apple's Xcode Cloud only (`ci_scripts/`). The signing key never goes to GitHub or anywhere else.
- To fill in before submitting: the App Store link in `Shared/AppInfo.swift`. `scripts/preflight.sh` checks them.
- The name is a working name. Check it before making the iCloud container, which can't be renamed or deleted.

Sample photos are CC BY 2.0 and credited in `design/photo-credits.txt`. The typeface is Instrument Sans (SIL Open Font License).
