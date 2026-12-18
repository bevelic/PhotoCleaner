import Foundation

/// Persists AI selection results per (groupID, model) to avoid re-billing and support resume after pause.
public final class PhotoAnalysisCacheStore: @unchecked Sendable {
    private let storageURL: URL
    private let lock = NSLock()
    private var entries: [String: PhotoGroupAIResult] = [:]

    public init(storageURL: URL? = nil) {
        if let storageURL {
            self.storageURL = storageURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.storageURL = appSupport
                .appendingPathComponent("PhotoCleaner", isDirectory: true)
                .appendingPathComponent("photo-ai-cache.json", isDirectory: false)
        }
        self.entries = Self.load(from: self.storageURL)
    }

    public func result(for groupID: String, model: String) -> PhotoGroupAIResult? {
        lock.lock()
        defer { lock.unlock() }
        return entries[cacheKey(groupID: groupID, model: model)]
    }

    public func save(_ result: PhotoGroupAIResult, for groupID: String, model: String) {
        lock.lock()
        defer { lock.unlock() }
        entries[cacheKey(groupID: groupID, model: model)] = result
        persistLocked()
    }

    public func clearAll() {
        lock.lock()
        defer { lock.unlock() }
        entries.removeAll()
        persistLocked()
    }

    public var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return entries.count
    }

    private func cacheKey(groupID: String, model: String) -> String {
        "\(groupID)::\(model.lowercased())"
    }

    private func persistLocked() {
        let dir = storageURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        if let data = try? encoder.encode(entries) {
            try? data.write(to: storageURL, options: .atomic)
        }
    }

    private static func load(from url: URL) -> [String: PhotoGroupAIResult] {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: PhotoGroupAIResult].self, from: data) else {
            return [:]
        }
        return decoded
    }
}
