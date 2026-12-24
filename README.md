# Couples photo widget (iPhone)

Send a photo and it shows up on your partner's Home Screen. Theirs shows up on yours.

**Status: design and plan only. No app code until the look, logo, price and plan are approved.**

- Design page (5 looks, 5 logos, 31 workflow screens): https://claude.ai/artifact/4NhSPxXvyeGURHzJWNacNP, copy in `design/page/`
- A to Z plan: https://claude.ai/artifact/EaYRjdonKoRezrh8nYkFRe
- `design/source/`: HTML and scripts that draw the screens. `design/photo-credits.txt`: sample photos, for mockups only.

## Rules

- Zero running cost: no server, account, ads, tracking or outside packages. Sync uses CloudKit sharing.
- iOS 26 or newer, SwiftUI, StoreKit 2.
- First build step is a bare sync test on two iPhones with two Apple accounts, measuring speed and cost. Stop if it is too slow or not free.
- Photo alerts subscribe to a separate `Arrival` record type, so clearing old photos never sends a false alert.
- Never claim the widget updates instantly.
- Mac builds are started by hand only and use the free minutes shared with the other apps.
