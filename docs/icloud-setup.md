# iCloud setup

Needs the Apple developer membership. Do this once, after the name is final.

1. Make the app IDs `app.sill.couple` and `app.sill.couple.widget`, the app group, and the iCloud container in `Shared/AppInfo.swift`. Turn on iCloud, push alerts, app groups and Sensitive Content Analysis for both.
2. Run the app on a real iPhone, invite, join, send, delete and report once. In development, iCloud makes the record types by itself.
3. In the CloudKit Console, open Security Roles for the public database:
   - `Report`: signed-in people (`_icloud`) may create. Remove read for everyone (`_world`) and for signed-in people. Only the developer reads them, in the console.
   - `Barred`: everyone may read. Nobody may create or change it except the developer. Remove create for `_icloud`.
4. Check both rules with a second Apple account before going on: it must not be able to read a report or add a `Barred` record.
5. Deploy the schema to production. This can't be undone, only added to.

## Handling a report

1. Read new `Report` records in the console every day. The aim is an answer within 24 hours.
2. If it shows abuse, add a public `Barred` record named `barred-` plus the SHA-256 of the `sender` value (lowercase hex): `printf %s "$SENDER" | shasum -a 256`. That account can't share in the app from the next time it opens.
3. Suspected sexual content involving anyone under 18 has to be reported to NCMEC (CyberTipline) in the United States, and kept as the law requires. Get this step reviewed by a lawyer before launch.
4. Delete the report once it is handled, unless the law says to keep it.
