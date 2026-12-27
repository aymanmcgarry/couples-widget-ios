import CloudKit
import CryptoKit
import Foundation

/// Shares photos through the two people's own iCloud accounts. There is no server of ours.
///
/// The host's private database holds one zone, shared with exactly one other person:
///   Person   one per side, named "host" and "guest"
///   Photo    the picture, its words, when and where it was sent
///   Removed  a photo someone deleted from both phones (a plain deletion only means "cleared from iCloud")
///   Heart    a heart on a received photo, one per photo. Not on once it was taken back
///   Together the one "together since" date, for both
///   ArrivalForHost / ArrivalForGuest   one record each, rewritten when there is something new.
///            Alerts listen to these alone, so clearing old photos never sends one.
struct LiveCloud: Cloud {
    private var container: CKContainer { CKContainer(identifier: AppInfo.cloud) }

    private enum Kind {
        static let person = "Person", photo = "Photo", removed = "Removed", report = "Report", barred = "Barred", blocked = "Blocked", heart = "Heart", together = "Together"
        static func arrival(for side: Side) -> String { side == .host ? "ArrivalForHost" : "ArrivalForGuest" }
    }

    private func database(_ side: Side) -> CKDatabase {
        side == .host ? container.privateCloudDatabase : container.sharedCloudDatabase
    }

    private func zone(_ couple: Couple) -> CKRecordZone.ID {
        CKRecordZone.ID(zoneName: couple.space, ownerName: couple.spaceOwner)
    }

    // MARK: Account

    func account() async -> CloudAccount {
        switch try? await container.accountStatus() {
        case .available: .ready
        case .noAccount, .restricted: .signedOut
        default: .unavailable
        }
    }

    // MARK: Inviting and joining

    func createSpace(me: Person) async throws -> NewSpace {
        try await translate {
            let name = "couple-" + UUID().uuidString
            let zone = try await container.privateCloudDatabase.save(CKRecordZone(zoneName: name))
            let share = CKShare(recordZoneID: zone.zoneID)
            share.publicPermission = .none
            share[CKShare.SystemFieldKey.title] = me.name
            let invitee = CKShare.Participant.oneTimeURLParticipant()
            invitee.permission = .readWrite
            share.addParticipant(invitee)
            let saved = try await write([share, record(for: me, side: .host, in: zone.zoneID)], to: container.privateCloudDatabase)
            guard let savedShare = saved.compactMap({ $0 as? CKShare }).first, let link = oneTimeLink(savedShare) else {
                throw CloudProblem.other("No link")
            }
            return NewSpace(space: name, spaceOwner: zone.zoneID.ownerName, inviteURL: link)
        }
    }

    /// Cancels the old unused link and makes a fresh one.
    func newLink(for couple: Couple) async throws -> URL {
        try await translate {
            let share = try await self.share(for: couple)
            for participant in share.participants where participant.role != .owner { share.removeParticipant(participant) }
            let invitee = CKShare.Participant.oneTimeURLParticipant()
            invitee.permission = .readWrite
            share.addParticipant(invitee)
            let saved = try await write([share], to: container.privateCloudDatabase, policy: .ifServerRecordUnchanged)
            guard let savedShare = saved.first as? CKShare, let link = oneTimeLink(savedShare) else { throw CloudProblem.other("No link") }
            return link
        }
    }

    private func oneTimeLink(_ share: CKShare) -> URL? {
        share.participants.lazy
            .filter { $0.role != .owner }
            .compactMap { share.oneTimeURL(for: $0.participantID) }
            .first
    }

    private func share(for couple: Couple) async throws -> CKShare {
        let id = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zone(couple))
        guard let share = try await database(couple.side).record(for: id) as? CKShare else { throw CloudProblem.spaceGone }
        return share
    }

    func join(_ invitation: Invitation, me: Person) async throws -> SpaceToClose {
        guard let metadata = invitation.metadata as? CKShare.Metadata else { throw CloudProblem.linkUsed }
        return try await translate {
            let share: CKShare
            do {
                share = metadata.participantStatus == .accepted ? metadata.share : try await container.accept(metadata)
            } catch let error as CKError where [.unknownItem, .participantMayNeedVerification, .zoneNotFound, .permissionFailure].contains(error.code) {
                throw CloudProblem.linkUsed
            }
            let zone = share.recordID.zoneID
            try await write([record(for: me, side: .guest, in: zone), arrival(for: .host, in: zone)], to: container.sharedCloudDatabase)
            return SpaceToClose(space: zone.zoneName, spaceOwner: zone.ownerName, side: .guest)
        }
    }

    /// Finds sharing that was set up on this person's other device, or on this phone before a reinstall.
    func existingCouple() async throws -> Couple? {
        try await translate {
            for side in [Side.host, .guest] {
                for zone in try await database(side).allRecordZones() where zone.zoneID.zoneName.hasPrefix("couple-") {
                    let found = try await database(side).records(for: Side.both.map { CKRecord.ID(recordName: $0.rawValue, zoneID: zone.zoneID) })
                    var changes = CloudChanges()
                    for (_, result) in found { if let record = try? result.get() { read(record, side: side, into: &changes) } }
                    guard let me = changes.people[side], !me.hasLeft, changes.people[side.other]?.hasLeft != true else { continue }
                    var couple = Couple(space: zone.zoneID.zoneName, spaceOwner: zone.zoneID.ownerName, side: side,
                                        stage: changes.people[side.other] == nil ? .inviting : .together,
                                        me: me, partner: changes.people[side.other])
                    if couple.stage == .inviting { couple.inviteURL = try? oneTimeLink(await self.share(for: couple)) }
                    return couple
                }
            }
            return nil
        }
    }

    // MARK: Sending

    func save(_ person: Person, in couple: Couple, tellPartner: Bool) async throws {
        try await translate {
            var records = [record(for: person, side: couple.side, in: zone(couple))]
            if tellPartner { records.append(arrival(for: couple.side.other, in: zone(couple))) }
            try await write(records, to: database(couple.side))
        }
    }

    func send(_ photo: Photo, file: URL, in couple: Couple) async throws {
        try await translate {
            try await write([record(for: photo, file: file, in: couple), arrival(for: couple.side.other, in: zone(couple))], to: database(couple.side))
        }
    }

    func remove(_ ids: [String], in couple: Couple) async throws {
        try await translate {
            for ids in inBatches(ids) {
                try await write(ids.map { removedMark($0, in: couple) }, to: database(couple.side))
                try await delete(ids + ids.map(heartName), in: couple)
            }
        }
    }

    private func heartName(_ photo: String) -> String { "heart-" + photo }

    func sendHeart(_ photo: String, at date: Date?, in couple: Couple) async throws {
        try await translate {
            let record = heart(on: photo, at: date, in: couple)
            // Taking a heart back is quiet.
            try await write(date == nil ? [record] : [record, arrival(for: couple.side.other, in: zone(couple))], to: database(couple.side))
        }
    }

    func saveSince(_ day: String?, in couple: Couple) async throws {
        try await translate {
            try await write([togetherSince(day, in: couple)], to: database(couple.side))
        }
    }

    func clear(_ ids: [String], in couple: Couple) async throws {
        try await translate { for ids in inBatches(ids) { try await delete(ids, in: couple) } }
    }

    /// iCloud refuses more than 400 records in one request.
    func inBatches(_ ids: [String]) -> [[String]] {
        stride(from: 0, to: ids.count, by: 200).map { Array(ids[$0..<min($0 + 200, ids.count)]) }
    }

    private func delete(_ ids: [String], in couple: Couple) async throws {
        let records = ids.map { CKRecord.ID(recordName: $0, zoneID: zone(couple)) }
        let (_, deleted) = try await database(couple.side).modifyRecords(saving: [], deleting: records, savePolicy: .changedKeys, atomically: false)
        for (_, result) in deleted {
            do { try result.get() } catch let error as CKError where error.code == .unknownItem {}
        }
    }

    // MARK: Receiving

    func changes(in couple: Couple, since bookmark: Data?) async throws -> CloudChanges {
        try await translate {
            let database = self.database(couple.side), zone = self.zone(couple)
            var changes = CloudChanges()
            var token = bookmark.flatMap { try? NSKeyedUnarchiver.unarchivedObject(ofClass: CKServerChangeToken.self, from: $0) }
            var more = true
            while more {
                let page: (modificationResultsByID: [CKRecord.ID: Result<CKDatabase.RecordZoneChange.Modification, any Error>],
                           deletions: [CKDatabase.RecordZoneChange.Deletion], changeToken: CKServerChangeToken, moreComing: Bool)
                do {
                    page = try await database.recordZoneChanges(inZoneWith: zone, since: token)
                } catch let error as CKError where error.code == .changeTokenExpired {
                    token = nil
                    continue
                } catch let error as CKError where [.zoneNotFound, .userDeletedZone].contains(error.code) {
                    changes.spaceIsGone = true
                    return changes
                }
                for (_, result) in page.modificationResultsByID {
                    read(try result.get().record, side: couple.side, into: &changes)
                }
                token = page.changeToken
                more = page.moreComing
            }
            changes.bookmark = try token.map { try NSKeyedArchiver.archivedData(withRootObject: $0, requiringSecureCoding: true) }
            return changes
        }
    }

    func read(_ record: CKRecord, side: Side, into changes: inout CloudChanges) {
        if let share = record as? CKShare {
            if side == .host {
                let joined = share.participants.filter { $0.role != .owner && $0.acceptanceStatus == .accepted }
                changes.partnerIsGone = joined.isEmpty
                changes.partnerID = joined.first?.userIdentity.userRecordID?.recordName
            } else {
                changes.partnerID = share.owner.userIdentity.userRecordID?.recordName
            }
            return
        }
        switch record.recordType {
        case Kind.person:
            guard let who = Side(rawValue: record.recordID.recordName) else { return }
            changes.people[who] = Person(
                name: tidy(record["name"] as? String ?? "", limit: Limits.name),
                zone: record["place"] as? String ?? TimeZone.current.identifier,
                plusUntil: record["plusUntil"] as? Date,
                seenThrough: record["seenThrough"] as? Date,
                hasLeft: (record["hasLeft"] as? Int64 ?? 0) == 1,
                format: (record["version"] as? Int64).map(Int.init)
            )
        case Kind.photo:
            guard let who = (record["side"] as? String).flatMap(Side.init(rawValue:)), let sentAt = record["sentAt"] as? Date else { return }
            changes.photos.append(ArrivedPhoto(
                id: record.recordID.recordName, side: who, words: record["words"] as? String ?? "", sentAt: sentAt,
                zone: record["place"] as? String ?? TimeZone.current.identifier, file: (record["picture"] as? CKAsset)?.fileURL,
                frame: record["frame"] as? String
            ))
        case Kind.removed:
            if let id = record["photo"] as? String { changes.removed.append(id) }
        case Kind.heart:
            guard let id = record["photo"] as? String, let who = (record["side"] as? String).flatMap(Side.init(rawValue:)) else { return }
            changes.hearts.append(ArrivedHeart(photo: id, side: who, at: (record["isOn"] as? Int64) == 1 ? record["at"] as? Date ?? record.modificationDate ?? .now : nil))
        case Kind.together:
            changes.since = ArrivedSince(day: record["since"] as? String)  // An empty one isn't a real day, so the date goes.
        default:
            break
        }
    }

    // MARK: Leaving

    func close(_ space: SpaceToClose) async throws {
        try await translate {
            let zone = CKRecordZone.ID(zoneName: space.space, ownerName: space.spaceOwner)
            do {
                if space.side == .host {
                    // Deletes every photo still in iCloud and ends the share for both.
                    try await container.privateCloudDatabase.deleteRecordZone(withID: zone)
                } else {
                    // Tells the host plainly. If this fails, the host still sees it in the share's list of people.
                    let gone = Person(name: "", zone: "GMT", hasLeft: true)
                    _ = try? await write([record(for: gone, side: .guest, in: zone)], to: container.sharedCloudDatabase)
                    // Deleting the share from the shared database removes only this person from it.
                    try await container.sharedCloudDatabase.deleteRecord(withID: CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zone))
                }
            } catch let error as CKError where [.zoneNotFound, .userDeletedZone, .unknownItem].contains(error.code) {
                // Already gone.
            }
        }
    }

    // MARK: Alerts

    static var alert: CKSubscription.NotificationInfo {
        let info = CKSubscription.NotificationInfo()
        // Apple sends this text itself, so it can't carry a name.
        info.alertBody = String(localized: "Something new from your person")
        info.soundName = "default"
        info.shouldSendContentAvailable = true
        return info
    }

    /// Listens only for the record the other person rewrites when there is something new for this side.
    static func subscription(for side: Side) -> CKDatabaseSubscription {
        let subscription = CKDatabaseSubscription(subscriptionID: "arrivals-" + side.rawValue)
        subscription.recordType = Kind.arrival(for: side)
        subscription.notificationInfo = alert
        return subscription
    }

    func subscribe(as side: Side) async throws {
        try await translate {
            let (saved, _) = try await database(side).modifySubscriptions(saving: [Self.subscription(for: side)], deleting: [])
            for (_, result) in saved { _ = try result.get() }
        }
    }

    // MARK: Safety

    /// Reports go to the app's public database. Its rules let anyone signed in add one and let only us read them.
    func report(_ report: PhotoReport) async throws {
        try await translate {
            _ = try await container.publicCloudDatabase.save(record(for: report))
        }
    }

    func record(for report: PhotoReport) -> CKRecord {
        let record = CKRecord(recordType: Kind.report)
        record["picture"] = CKAsset(fileURL: report.photoFile)
        record["words"] = report.words
        record["reason"] = report.reason
        record["sender"] = report.senderID
        return record
    }

    func isBarred() async throws -> Bool {
        try await translate {
            let me = try await container.userRecordID().recordName
            let code = SHA256.hash(data: Data(me.utf8)).map { String(format: "%02x", $0) }.joined()
            do {
                _ = try await container.publicCloudDatabase.record(for: CKRecord.ID(recordName: "barred-" + code))
                return true
            } catch let error as CKError where error.code == .unknownItem {
                return false
            }
        }
    }

    /// Kept in the person's own private iCloud, so a block survives a new phone.
    func saveBlockList(_ people: [BlockedPerson]) async throws {
        try await translate {
            let record = CKRecord(recordType: Kind.blocked, recordID: CKRecord.ID(recordName: "blocked"))
            record["people"] = try JSONEncoder().encode(people)
            try await write([record], to: container.privateCloudDatabase, atomically: false)
        }
    }

    func blockList() async throws -> [BlockedPerson] {
        try await translate {
            do {
                let record = try await container.privateCloudDatabase.record(for: CKRecord.ID(recordName: "blocked"))
                return try (record["people"] as? Data).map { try JSONDecoder().decode([BlockedPerson].self, from: $0) } ?? []
            } catch let error as CKError where error.code == .unknownItem {
                return []
            }
        }
    }

    // MARK: Records. What one phone writes here, the other reads in `read`. AppTests/RecordTests checks that they agree.

    func record(for photo: Photo, file: URL, in couple: Couple) -> CKRecord {
        let record = CKRecord(recordType: Kind.photo, recordID: CKRecord.ID(recordName: photo.id, zoneID: zone(couple)))
        record["picture"] = CKAsset(fileURL: file)
        record["words"] = photo.words
        record["frame"] = photo.frame
        record["sentAt"] = photo.sentAt
        record["place"] = photo.zone
        record["side"] = couple.side.rawValue
        record["version"] = Format.cloud
        return record
    }

    func removedMark(_ photo: String, in couple: Couple) -> CKRecord {
        let record = CKRecord(recordType: Kind.removed, recordID: CKRecord.ID(recordName: "removed-" + photo, zoneID: zone(couple)))
        record["photo"] = photo
        return record
    }

    func heart(on photo: String, at date: Date?, in couple: Couple) -> CKRecord {
        let record = CKRecord(recordType: Kind.heart, recordID: CKRecord.ID(recordName: heartName(photo), zoneID: zone(couple)))
        record["photo"] = photo
        record["side"] = couple.side.rawValue
        // iCloud keeps a field that is only left empty, so taking a heart back is written out.
        record["isOn"] = date == nil ? 0 : 1
        record["at"] = date ?? .now
        return record
    }

    func togetherSince(_ day: String?, in couple: Couple) -> CKRecord {
        let record = CKRecord(recordType: Kind.together, recordID: CKRecord.ID(recordName: "together", zoneID: zone(couple)))
        // Empty means removed. A missing field would leave the old date in iCloud.
        record["since"] = day ?? ""
        return record
    }

    func record(for person: Person, side: Side, in zone: CKRecordZone.ID) -> CKRecord {
        let record = CKRecord(recordType: Kind.person, recordID: CKRecord.ID(recordName: side.rawValue, zoneID: zone))
        record["name"] = person.name
        record["place"] = person.zone
        record["plusUntil"] = person.plusUntil
        record["seenThrough"] = person.seenThrough
        record["hasLeft"] = person.hasLeft ? 1 : 0
        record["version"] = Format.cloud
        return record
    }

    func arrival(for side: Side, in zone: CKRecordZone.ID) -> CKRecord {
        let kind = Kind.arrival(for: side)
        let record = CKRecord(recordType: kind, recordID: CKRecord.ID(recordName: kind, zoneID: zone))
        record["at"] = Date.now
        return record
    }

    @discardableResult
    private func write(
        _ records: [CKRecord], to database: CKDatabase,
        policy: CKModifyRecordsOperation.RecordSavePolicy = .allKeys, atomically: Bool = true
    ) async throws -> [CKRecord] {
        let (saved, _) = try await database.modifyRecords(saving: records, deleting: [], savePolicy: policy, atomically: atomically)
        return try saved.values.map { try $0.get() }
    }

    // MARK: Helpers

    /// Turns iCloud's many errors into the few the app can act on.
    func translate<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch let problem as CloudProblem {
            throw problem
        } catch let error as CKError {
            switch error.code {
            case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy,
                 .accountTemporarilyUnavailable, .serverResponseLost, .operationCancelled:
                throw CloudProblem.offline
            case .notAuthenticated: throw CloudProblem.signedOut
            case .quotaExceeded: throw CloudProblem.storageFull
            case .zoneNotFound, .userDeletedZone: throw CloudProblem.spaceGone
            default: throw CloudProblem.other(error.localizedDescription)
            }
        }
    }
}
