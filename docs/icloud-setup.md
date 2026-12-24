# iCloud setup

Needs the Apple developer membership. Do this once, after the name is final.

1. Make the app IDs `app.sill.couple` and `app.sill.couple.widget`, the app group, and the iCloud container in `Shared/AppInfo.swift`. Turn on iCloud, push alerts, app groups and Sensitive Content Analysis for both.
2. Run the app on two real iPhones with two Apple accounts. Development makes each record type and field the first time it is written, and Production refuses anything that was never made. So cover every one:

   | Record type | Fields | Made by |
   | --- | --- | --- |
   | `Person` | name, place, plusUntil, seenThrough, hasLeft, version | Join from both sides, buy Plus, open a photo, stop sharing |
   | `Photo` | picture, words, frame, sentAt, place, side, version | Send a photo with words and a frame |
   | `Removed` | photo | Delete a photo |
   | `ArrivalForHost`, `ArrivalForGuest` | at | Send from each phone |
   | `Heart` | photo, side, isOn, at | Send a heart from each phone, then take one back |
   | `Together` | since | Set the date, then remove it |
   | `Blocked` | people | Block someone |
   | `Report` | picture, words, reason, sender | Report a photo that has words |
   | `Barred` | none | The app never makes this one. Add the type by hand in the console |

3. In the CloudKit Console, open Security Roles for the public database:
   - `Report`: signed-in people (`_icloud`) may create. Remove read for everyone (`_world`) and for signed-in people. Only the developer reads them, in the console.
   - `Barred`: everyone may read. Nobody may create or change it except the developer. Remove create for `_icloud`.
4. Check both rules with a second Apple account before going on: it must not be able to read a report or add a `Barred` record.
5. Add one index: on `Report`, make `recordName` queryable. The console needs it to list the reports. The app itself needs none: it only fetches records by name and reads zone changes, and never runs a query (checked in the code December 24, 2026). If a query is ever added, add its index here too, because a missing index in Production can look like an empty result.
6. Compare the types and fields with the table above, then deploy the schema to Production, with the index and the security roles. This can't be undone, only added to.
7. Install the TestFlight build on two iPhones with two Apple accounts. TestFlight uses Production, which starts empty. Test again: invite and join, send both ways with words and a frame, the alert, a heart both ways and taking one back, the together-since date set on one phone and changed on the other, delete, report, block, and stop sharing. Then find that report in the Production console, and repeat step 4 there.
8. Two partners can be on different versions of the app for weeks. Only ever add types and fields: never rename one, or give an old one a new meaning. Older apps skip what they don't know, and look through iCloud again after they update. `Person.format` says which version the partner writes, so check it before sending something an older app can't show. Test every update with the old version on one phone and the new one on the other.
9. Do steps 5 to 7 again whenever an update adds a record type, a field or a query.

## Handling a report

1. Read new `Report` records in the console every day. The aim is an answer within 24 hours.
2. If it shows abuse, add a public `Barred` record named `barred-` plus the SHA-256 of the `sender` value (lowercase hex): `printf %s "$SENDER" | shasum -a 256`. That account can't share in the app from the next time it opens.
3. Suspected sexual content involving anyone under 18 has to be reported to NCMEC (CyberTipline) in the United States, and kept as the law requires. Get this step reviewed by a lawyer before launch.
4. Delete the report once it is handled, unless the law says to keep it.
