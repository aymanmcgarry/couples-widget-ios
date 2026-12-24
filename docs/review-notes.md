# Notes for Apple's reviewer (draft)

Couples Photo Widget: Sill. On the Home Screen the app is called Sill.

This app shares photos between exactly two people who invited each other. There is no feed, search, chat or contact with strangers. What makes it different: every photo shows the sender's local time, on the widget too, for couples in different places.

**To try it** you need two devices with two Apple accounts. A recording from two real iPhones is attached. It shows sending, the Plus screen that opens by itself once, and a purchase.
1. On the first, tap Take the first photo, add a name, and send the invite to the second.
2. On the second, open the link and tap Join.
3. Either one can now tap Show … your day. The photo appears in the other's app and widget. Apple decides when a widget refreshes; opening the app shows it at once.

**Guideline 1.2**
- Filtering: received photos are checked on the device with SensitiveContentAnalysis. Flagged photos are covered and never shown on a widget. That check only works for people who have Sensitive Content Warning or Communication Safety turned on, so it does not cover everyone.
- Reporting: Report this photo, under every received photo. We read reports daily.
- Blocking: Settings > Block, also offered in the report. It ends sharing at once and refuses new invites.
- Accounts that abuse others are shut out of sharing. The terms say so.
- Contact: Settings > Contact us.

**Services used:** CloudKit and StoreKit. No server of ours, no account, no outside code.

**Plus** is an auto-renewing subscription. What is new each month: an app update with 1 photo frame and 10 photo ideas. Settings > New each month shows everything this version contains, and nothing is locked by date. Plus also adds the wide, large and Lock Screen widgets, opens photos older than the newest 20, and brings back old photos. One payment covers both people while they share. Sending photos is free without limit.

The offer opens by itself once ever, a moment after someone sends a photo to a partner whose photo they already have. Close is at the top right from the start. After that it opens only from Settings > Plus or by tapping a Plus feature.
