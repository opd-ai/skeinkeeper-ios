//
//  CloudSyncManager.swift
//  Untitled3
//
//  Optional iCloud sync of the stash, projects, wishlist and tool case.
//  Built on the app's export/import model: one JSON snapshot payload in a
//  single private-database CloudKit record, with photos as CKAssets.
//  Off by default; degrades gracefully to local-only when iCloud is
//  unavailable.
//

import CloudKit
import SwiftUI

@MainActor
final class CloudSyncManager: ObservableObject {
    enum Status: Equatable {
        case disabled
        case syncing
        case upToDate
        case iCloudOff
        case error(String)
    }

    @Published private(set) var status: Status = .disabled
    @Published private(set) var isEnabled: Bool

    weak var store: StashStore?

    private static let containerID = "iCloud.com.organizationName.Untitled3"
    private static let recordType = "StashSnapshot"
    private static let recordName = "current"
    private static let enabledKey = "icloudSyncEnabled"

    /// Created lazily: nothing touches CloudKit until the user turns sync on,
    /// so the app behaves identically to its local-only version by default.
    private lazy var container: CKContainer = CKContainer(identifier: Self.containerID)

    private var database: CKDatabase { container.privateCloudDatabase }

    private var syncTask: Task<Void, Never>?

    init() {
        isEnabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        status = isEnabled ? .syncing : .disabled
    }

    // MARK: Controls

    func setEnabled(_ enabled: Bool) {
        syncTask?.cancel()
        isEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
        if enabled {
            status = .syncing
            syncTask = Task { await runSync() }
        } else {
            status = .disabled
        }
    }

    /// Runs one sync cycle at launch (and whenever the app returns to the
    /// foreground), so changes made on other devices arrive without a push.
    func refreshNow() {
        guard isEnabled else { return }
        syncTask?.cancel()
        syncTask = Task { await runSync() }
    }

    /// Debounced push after local data changes.
    func pushSoon() {
        guard isEnabled else { return }
        syncTask?.cancel()
        syncTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard !Task.isCancelled else { return }
            await self?.runSync()
        }
    }

    // MARK: Sync cycle

    private func runSync() async {
        guard isEnabled, let store else { return }
        status = .syncing
        do {
            guard try await container.accountStatus() == .available else {
                status = .iCloudOff
                return
            }
            // Pull-merge-push, retrying when another device saved the
            // record between our fetch and our save.
            var attempt = 0
            while true {
                attempt += 1
                let record = try? await database.record(
                    for: CKRecord.ID(recordName: Self.recordName)
                )
                if let record {
                    // Photos first, so merged entries find their files.
                    applyRemotePhotos(from: record, store: store)
                    if let payload = store.decodeSyncPayload(record["payload"] as? Data) {
                        store.mergeSyncPayload(payload)
                    }
                    do {
                        try await upload(store: store, existing: record)
                        break
                    } catch let error as CKError where error.code == .serverRecordChanged {
                        if attempt >= 3 { throw error }
                        continue // the next attempt fetches the server's newer record
                    }
                } else {
                    // First device to sync: create the snapshot record.
                    try await upload(store: store, existing: nil)
                    break
                }
            }
            status = .upToDate
        } catch is CancellationError {
            // A newer sync superseded this one.
        } catch {
            status = .error("Sync failed — changes stay on this device.")
        }
    }

    /// Writes photos that arrived from iCloud but aren't on disk yet.
    private func applyRemotePhotos(from record: CKRecord, store: StashStore) {
        guard let names = record["photoNames"] as? [String],
              let assets = record["photos"] as? [CKAsset] else { return }
        for (index, name) in names.enumerated() where index < assets.count {
            guard !store.photoExists(name),
                  let fileURL = assets[index].fileURL,
                  let data = try? Data(contentsOf: fileURL) else { continue }
            try? store.writePhoto(data, name: name)
        }
    }

    private func upload(store: StashStore, existing: CKRecord?) async throws {
        let payload = store.currentSyncPayload()
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(payload)

        var assets: [CKAsset] = []
        let names = store.referencedPhotoNames()
        for name in names {
            let url = store.photoFileURL(name)
            if FileManager.default.fileExists(atPath: url.path) {
                assets.append(CKAsset(fileURL: url))
            }
        }

        let record = existing ?? CKRecord(
            recordType: Self.recordType,
            recordID: CKRecord.ID(recordName: Self.recordName)
        )
        record["payload"] = data as NSData
        record["deviceID"] = store.deviceID as NSString
        record["exportedAt"] = payload.exportedAt as NSDate
        record["photoNames"] = names as NSArray
        record["photos"] = assets as NSArray
        _ = try await database.save(record)
    }
}