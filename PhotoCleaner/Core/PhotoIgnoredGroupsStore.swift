import Foundation

public struct IgnoredPhotoGroupRecord: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let photoIDs: [String]
    public let displayTitle: String
    public let createdAt: Date

    public init(photoIDs: [String], displayTitle: String, createdAt: Date = Date()) {
        let sorted = Array(Set(photoIDs)).sorted()
        self.id = sorted.joined(separator: "|")
        self.photoIDs = sorted
        self.displayTitle = displayTitle
        self.createdAt = createdAt
    }
}

public struct IgnoredPhotoItemRecord: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let displayName: String
    public let createdAt: Date

    public init(id: String, displayName: String, createdAt: Date = Date()) {
        self.id = id
        self.displayName = displayName
        self.createdAt = createdAt
    }
}

/// Persists user-confirmed photo groups (either explicitly ignored or kept subsets after partial cleanup)
/// and individual photos (screenshots, blurry shots, large videos) so they never reappear unless restored.
public final class PhotoIgnoredGroupsStore: @unchecked Sendable {
    private struct StoragePayload: Codable {
        var groups: [IgnoredPhotoGroupRecord]
        var items: [IgnoredPhotoItemRecord]

        init(groups: [IgnoredPhotoGroupRecord] = [], items: [IgnoredPhotoItemRecord] = []) {
            self.groups = groups
            self.items = items
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.groups = try container.decodeIfPresent([IgnoredPhotoGroupRecord].self, forKey: .groups) ?? []
            self.items = try container.decodeIfPresent([IgnoredPhotoItemRecord].self, forKey: .items) ?? []
        }
    }

    private let fileURL: URL
    private let lock = NSLock()
    private var groups: [IgnoredPhotoGroupRecord] = []
    private var items: [IgnoredPhotoItemRecord] = []

    public static var defaultStorageURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport
            .appendingPathComponent("PhotoCleaner", isDirectory: true)
            .appendingPathComponent("photo_ignored.json", isDirectory: false)
    }

    public init(fileURL: URL = PhotoIgnoredGroupsStore.defaultStorageURL) {
        self.fileURL = fileURL
        let payload = Self.load(from: fileURL)
        self.groups = payload.groups
        self.items = payload.items
    }

    public func allIgnoredGroups() -> [IgnoredPhotoGroupRecord] {
        lock.lock()
        defer { lock.unlock() }
        return groups
    }

    public func allIgnoredItems() -> [IgnoredPhotoItemRecord] {
        lock.lock()
        defer { lock.unlock() }
        return items
    }

    public var totalIgnoredCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return groups.count + items.count
    }

    public func ignoreGroup(photoIDs: [String], displayTitle: String) {
        let record = IgnoredPhotoGroupRecord(photoIDs: photoIDs, displayTitle: displayTitle)
        guard !record.photoIDs.isEmpty else { return }

        lock.lock()
        defer { lock.unlock() }
        if !groups.contains(where: { $0.id == record.id }) {
            groups.insert(record, at: 0)
            saveLocked()
        }
    }

    public func ignoreItem(id: String, displayName: String) {
        lock.lock()
        defer { lock.unlock() }
        if !items.contains(where: { $0.id == id }) {
            items.insert(IgnoredPhotoItemRecord(id: id, displayName: displayName), at: 0)
            saveLocked()
        }
    }

    public func removeIgnoredGroup(id: String) {
        lock.lock()
        defer { lock.unlock() }
        groups.removeAll { $0.id == id }
        saveLocked()
    }

    public func removeIgnoredItem(id: String) {
        lock.lock()
        defer { lock.unlock() }
        items.removeAll { $0.id == id }
        saveLocked()
    }

    public func clearAll() {
        lock.lock()
        defer { lock.unlock() }
        groups.removeAll()
        items.removeAll()
        saveLocked()
    }

    /// Returns true if every photo in the candidate group belongs to a previously confirmed-ignored group or ignored items.
    public func isGroupIgnored(photoIDs: [String]) -> Bool {
        let candidateSet = Set(photoIDs)
        guard !candidateSet.isEmpty else { return false }

        lock.lock()
        let snapshotGroups = groups
        let snapshotItemIDs = Set(items.map(\.id))
        lock.unlock()

        if candidateSet.isSubset(of: snapshotItemIDs) {
            return true
        }
        for group in snapshotGroups {
            let ignoredSet = Set(group.photoIDs)
            if candidateSet.isSubset(of: ignoredSet) {
                return true
            }
        }
        return false
    }

    public func isItemIgnored(id: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return items.contains { $0.id == id }
    }

    private func saveLocked() {
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let payload = StoragePayload(groups: groups, items: items)
        if let data = try? encoder.encode(payload) {
            try? data.write(to: fileURL, options: [.atomic])
        }
    }

    private static func load(from url: URL) -> StoragePayload {
        guard let data = try? Data(contentsOf: url) else {
            return StoragePayload()
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(StoragePayload.self, from: data)) ?? StoragePayload()
    }
}
