# Couples photo widget (iPhone)

Send a photo and it shows up on your partner's Home Screen. Theirs shows up on yours.

**Status: look and logo (2A Face to face) and price ($14.99 a year or $1.99 a month, covers both people) approved. No app code until the plan is approved.**

- Design page (chosen look, all 35 phone screens and two iPad screens, options not picked): https://claude.ai/artifact/4NhSPxXvyeGURHzJWNacNP, copy in `design/page/`
- A to Z plan: https://claude.ai/artifact/EaYRjdonKoRezrh8nYkFRe
- `design/source/`: HTML and scripts that draw the screens. `design/photo-credits.txt`: sample photos, for mockups only.
- `design/source/people/`: the man and woman are traced from a CC0 MakeHuman body model, with hair and clothes drawn by hand in `duoart.js`, so the art can ship in the app.

## Rules

- Zero running cost: no server, account, ads, tracking or outside packages. Sync uses CloudKit sharing.
- iOS 26 or newer, SwiftUI, StoreKit 2.
- First build step is a bare sync test on two iPhones with two Apple accounts, measuring speed and cost. Stop if it is too slow or not free.
- Photo alerts subscribe to a separate `Arrival` record type, so clearing old photos never sends a false alert.
- Never claim the widget updates instantly.
- Mac builds are started by hand only and use the free minutes shared with the other apps.
- Report, Block, Stop sharing and Contact are in from the first version. A report sends only that photo and the reason.
- Photos flagged by Apple's on-device sensitive content check stay covered and never reach the widget unless the person shows them. Never send off the device whether a photo was flagged.
- Widgets and Lock Screen widgets never show a price, an ad or an upgrade message. Without Plus, a Plus widget shows the latest photo.
- Runs on iPad with its own layout.
- To fill in before submission: `[contact address]` and `[privacy page link]`.
- No starter code copied from our other apps. No hidden features or remote switches.
