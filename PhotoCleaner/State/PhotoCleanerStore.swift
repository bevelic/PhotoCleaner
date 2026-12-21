import Foundation
import Observation
import SwiftUI

final class CancelFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }
}

@MainActor
@Observable
public final class PhotoCleanerStore {
    public let engine: PhotoCleanerEngine
    public let profileStore: PhotoAIProfileStore
    public let ignoredStore: PhotoIgnoredGroupsStore

    public var authStatus: PhotoLibraryAuthStatus = .notDetermined
    public var scanOptions = PhotoScanOptions()

    public var aiProfiles: [PhotoAIProfile] = []
    public var activeAIProfileID: UUID?

    public var similarGroups: [SimilarPhotoGroup] = []
    public var ignoredGroups: [IgnoredPhotoGroupRecord] = []
    public var totalScannedCount: Int = 0
    public var hasScanned = false
    public var selectedForDeletion: Set<String> = []

    public var isScanning = false
    public var isAnalyzingWithAI = false
    public var analyzingSingleGroupID: String?
    public var isDeleting = false

    public var scanProgress: PhotoScanProgress?
    public var errorMessage: String?
    public var statusMessage: String?

    public var showAISettings = false
    public var showDeleteConfirm = false

    private var scanCancelFlag: CancelFlag?
    private var aiCancelFlag: CancelFlag?

    private static let resolutionDefaultsKey = "PhotoCleaner.analysisMaxPixelDimension"

    public init(
        engine: PhotoCleanerEngine = PhotoCleanerEngine(),
        profileStore: PhotoAIProfileStore = PhotoAIProfileStore(),
        ignoredStore: PhotoIgnoredGroupsStore = PhotoIgnoredGroupsStore()
    ) {
        self.engine = engine
        self.profileStore = profileStore
        self.ignoredStore = ignoredStore
        self.aiProfiles = profileStore.allProfiles()
        self.activeAIProfileID = profileStore.activeProfile()?.id
        self.ignoredGroups = ignoredStore.allIgnoredGroups()
        self.authStatus = engine.sourceService.photoLibraryAuthorizationStatus()

        if UserDefaults.standard.object(forKey: Self.resolutionDefaultsKey) != nil {
            let savedDim = UserDefaults.standard.integer(forKey: Self.resolutionDefaultsKey)
            var opts = PhotoScanOptions()
            opts.analysisResolutionPreset = PhotoAnalysisResolutionPreset.closest(to: savedDim)
            self.scanOptions = opts
        }
    }

    // MARK: - Computed Properties

    public var activeAIProfile: PhotoAIProfile? {
        if let id = activeAIProfileID, let match = aiProfiles.first(where: { $0.id == id }) {
            return match
        }
        return aiProfiles.first
    }

    public var totalReclaimableBytes: Int64 {
        similarGroups.reduce(0) { $0 + $1.reclaimableBytes }
    }

    public var selectedDeletionBytes: Int64 {
        similarGroups
            .flatMap(\.photos)
            .filter { selectedForDeletion.contains($0.id) }
            .reduce(0) { $0 + $1.fileSize }
    }

    public var analyzedGroupCount: Int {
        similarGroups.filter { $0.aiResult != nil }.count
    }

    public var lowConfidenceGroupCount: Int {
        similarGroups.filter(\.isAILowConfidence).count
    }

    // MARK: - Authorization

    public func refreshAuthStatus() {
        authStatus = engine.sourceService.photoLibraryAuthorizationStatus()
    }

    public func requestPhotoLibraryPermission() async {
        authStatus = await engine.sourceService.requestPhotoLibraryAuthorization()
    }

    // MARK: - Profile & Options Management

    public func setActiveAIProfile(_ id: UUID) {
        activeAIProfileID = id
        profileStore.setActiveProfile(id: id)
        if let model = activeAIProfile?.model {
            for idx in similarGroups.indices {
                similarGroups[idx].aiResult = engine.cacheStore.result(for: similarGroups[idx].id, model: model)
                similarGroups[idx].aiError = nil
            }
            sortGroupsForReview()
        }
    }

    public func saveAIProfile(_ profile: PhotoAIProfile, apiKey: String) {
        profileStore.upsert(profile, apiKey: apiKey)
        aiProfiles = profileStore.allProfiles()
        if activeAIProfileID == nil {
            activeAIProfileID = profile.id
            profileStore.setActiveProfile(id: profile.id)
        }
    }

    public func deleteAIProfile(id: UUID) {
        profileStore.remove(id: id)
        aiProfiles = profileStore.allProfiles()
        activeAIProfileID = profileStore.activeProfile()?.id
    }

    public func apiKey(for profileID: UUID) -> String {
        profileStore.apiKey(for: profileID)
    }

    public func setAnalysisResolutionPreset(_ preset: PhotoAnalysisResolutionPreset) {
        scanOptions.analysisResolutionPreset = preset
        UserDefaults.standard.set(preset.rawValue, forKey: Self.resolutionDefaultsKey)
    }

    public func testAIProfile(_ profile: PhotoAIProfile, apiKey: String) async throws -> String {
        try await engine.llmClient.testConnection(profile: profile, apiKey: apiKey)
    }

    public func fetchAIModels(profile: PhotoAIProfile, apiKey: String) async throws -> [String] {
        try await engine.llmClient.fetchAvailableModels(profile: profile, apiKey: apiKey)
    }

    public func clearAICache() {
        engine.cacheStore.clearAll()
        for idx in similarGroups.indices {
            similarGroups[idx].aiResult = nil
            similarGroups[idx].aiError = nil
        }
        statusMessage = "已清空本地 AI 选片缓存"
    }

    // MARK: - Scan & Local Vision Grouping

    public func scanPhotos() async {
        guard !isScanning else { return }
        isScanning = true
        errorMessage = nil
        statusMessage = nil

        let cancelFlag = CancelFlag()
        scanCancelFlag = cancelFlag
        scanProgress = PhotoScanProgress(
            phase: .loadingLibrary,
            processedCount: 0,
            totalCount: 0,
            detail: "正在连接系统照片图库（含 iCloud）…"
        )

        refreshAuthStatus()
        if authStatus == .notDetermined {
            await requestPhotoLibraryPermission()
        }

        let options = scanOptions
        let modelName = activeAIProfile?.model
        let eng = engine

        let progressHandler: @Sendable (PhotoScanProgress) -> Void = { [weak self] progress in
            Task { @MainActor in
                guard let self else { return }
                if !self.authStatus.canReadPhotos {
                    self.refreshAuthStatus()
                }
                self.scanProgress = progress
            }
        }

        do {
            let outcome = try await eng.scanAndGroup(
                options: options,
                activeModelName: modelName,
                isCancelled: { cancelFlag.isCancelled },
                onProgress: progressHandler
            )

            refreshAuthStatus()
            if !outcome.wasCancelled {
                totalScannedCount = outcome.totalScannedPhotos
                similarGroups = outcome.groups.filter { group in
                    !ignoredStore.isGroupIgnored(photoIDs: group.photos.map(\.id))
                }
                sortGroupsForReview()
                selectedForDeletion = []
                hasScanned = true
                if similarGroups.contains(where: { $0.aiResult != nil }) {
                    applyRecommendations(aiOnly: true)
                }
            } else {
                statusMessage = "已取消扫描"
            }
        } catch {
            refreshAuthStatus()
            errorMessage = error.localizedDescription
        }

        scanProgress = nil
        scanCancelFlag = nil
        isScanning = false
    }

    public func cancelScan() {
        scanCancelFlag?.cancel()
    }

    // MARK: - AI Analysis

    public func analyzeAllGroupsWithAI(forceReanalyze: Bool = false) async {
        guard !isAnalyzingWithAI, !similarGroups.isEmpty else { return }
        guard let profile = activeAIProfile else {
            showAISettings = true
            return
        }

        let key = profileStore.apiKey(for: profile.id)
        if profile.apiProtocol.requiresAPIKey && !profile.isLocalEndpoint && key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errorMessage = "请先为「\(profile.name)」填写 API Key。"
            showAISettings = true
            return
        }

        isAnalyzingWithAI = true
        errorMessage = nil
        let cancelFlag = CancelFlag()
        aiCancelFlag = cancelFlag

        let snapshot = similarGroups
        let options = scanOptions
        let eng = engine

        let progressHandler: @Sendable (PhotoScanProgress) -> Void = { [weak self] progress in
            Task { @MainActor in
                self?.scanProgress = progress
            }
        }

        let updateHandler: @Sendable (String, PhotoGroupAIResult?, String?) -> Void = { [weak self] groupID, result, errMsg in
            Task { @MainActor in
                guard let self,
                      let idx = self.similarGroups.firstIndex(where: { $0.id == groupID }) else { return }
                if let result {
                    self.similarGroups[idx].aiResult = result
                    self.similarGroups[idx].aiError = nil
                    let group = self.similarGroups[idx]
                    if result.isLowConfidence {
                        for photo in group.photos {
                            self.selectedForDeletion.remove(photo.id)
                        }
                    } else {
                        for photo in group.photos {
                            if photo.id == result.bestPhotoID {
                                self.selectedForDeletion.remove(photo.id)
                            } else {
                                self.selectedForDeletion.insert(photo.id)
                            }
                        }
                    }
                } else if let errMsg {
                    self.similarGroups[idx].aiError = errMsg
                }
            }
        }

        await eng.analyzeGroups(
            snapshot,
            profile: profile,
            apiKey: key,
            options: options,
            forceReanalyze: forceReanalyze,
            isCancelled: { cancelFlag.isCancelled },
            onGroupUpdated: updateHandler,
            onProgress: progressHandler
        )

        scanProgress = nil
        aiCancelFlag = nil
        isAnalyzingWithAI = false

        sortGroupsForReview()
        let analyzed = analyzedGroupCount
        let lowConf = lowConfidenceGroupCount
        if lowConf > 0 {
            statusMessage = "AI 选片完成：已分析 \(analyzed) / \(similarGroups.count) 组，其中 \(lowConf) 组分差较小未自动勾选（已置顶），请人工确认。"
        } else {
            statusMessage = "AI 选片完成：已分析 \(analyzed) / \(similarGroups.count) 组，并自动保留每组最佳照片。"
        }
    }

    public func cancelAIAnalysis() {
        aiCancelFlag?.cancel()
    }

    public func analyzeSingleGroup(_ group: SimilarPhotoGroup, forceReanalyze: Bool = true) async {
        guard analyzingSingleGroupID == nil, !isAnalyzingWithAI else { return }
        guard let profile = activeAIProfile else {
            showAISettings = true
            return
        }

        let key = profileStore.apiKey(for: profile.id)
        if profile.apiProtocol.requiresAPIKey && !profile.isLocalEndpoint && key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errorMessage = "请先为「\(profile.name)」填写 API Key。"
            showAISettings = true
            return
        }

        analyzingSingleGroupID = group.id
        errorMessage = nil

        do {
            let result = try await engine.analyzeGroup(
                group,
                profile: profile,
                apiKey: key,
                options: scanOptions,
                forceReanalyze: forceReanalyze
            )
            if let idx = similarGroups.firstIndex(where: { $0.id == group.id }) {
                similarGroups[idx].aiResult = result
                similarGroups[idx].aiError = nil
                if result.isLowConfidence {
                    for photo in similarGroups[idx].photos {
                        selectedForDeletion.remove(photo.id)
                    }
                } else {
                    for photo in similarGroups[idx].photos {
                        if photo.id == result.bestPhotoID {
                            selectedForDeletion.remove(photo.id)
                        } else {
                            selectedForDeletion.insert(photo.id)
                        }
                    }
                }
            }
        } catch {
            if let idx = similarGroups.firstIndex(where: { $0.id == group.id }) {
                similarGroups[idx].aiError = error.localizedDescription
            }
            errorMessage = error.localizedDescription
        }

        analyzingSingleGroupID = nil
    }

    // MARK: - Selection & Deletion

    public func toggleDeletion(for photoID: String) {
        if selectedForDeletion.contains(photoID) {
            selectedForDeletion.remove(photoID)
        } else {
            selectedForDeletion.insert(photoID)
        }
    }

    public func keepOnlyPhoto(_ photoID: String, in group: SimilarPhotoGroup) {
        for photo in group.photos {
            if photo.id == photoID {
                selectedForDeletion.remove(photo.id)
            } else {
                selectedForDeletion.insert(photo.id)
            }
        }
    }

    public func applyRecommendations(aiOnly: Bool) {
        var next = selectedForDeletion
        if !aiOnly {
            next.removeAll()
        }
        for group in similarGroups {
            if aiOnly && group.aiResult == nil { continue }
            if group.isAILowConfidence {
                for photo in group.photos {
                    next.remove(photo.id)
                }
                continue
            }
            guard let keepID = aiOnly ? group.aiResult?.bestPhotoID : group.recommendedBestID else { continue }
            for photo in group.photos {
                if photo.id == keepID {
                    next.remove(photo.id)
                } else {
                    next.insert(photo.id)
                }
            }
        }
        selectedForDeletion = next
    }

    public func deleteSelectedPhotos() async {
        let selectedPhotos = similarGroups
            .flatMap(\.photos)
            .filter { selectedForDeletion.contains($0.id) }
        guard !selectedPhotos.isEmpty, !isDeleting else { return }

        isDeleting = true
        errorMessage = nil
        let ids = selectedPhotos.map(\.localIdentifier)

        do {
            let deletedLocalIDs = Set(try await engine.sourceService.deletePhotoLibraryAssets(localIdentifiers: ids))
            let deletedPhotoIDs = Set(selectedPhotos.filter { deletedLocalIDs.contains($0.localIdentifier) }.map(\.id))
            let freedBytes = selectedPhotos.filter { deletedPhotoIDs.contains($0.id) }.reduce(0) { $0 + $1.fileSize }

            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd HH:mm"
            var autoIgnored = 0

            similarGroups = similarGroups.compactMap { group in
                let deletedInGroup = group.photos.filter { deletedPhotoIDs.contains($0.id) }
                guard !deletedInGroup.isEmpty else { return group }

                let remaining = group.photos.filter { !deletedPhotoIDs.contains($0.id) }
                if remaining.count >= 2 {
                    let title = "\(remaining.count) 张已保留（\(formatter.string(from: group.captureDate))）"
                    ignoredStore.ignoreGroup(photoIDs: remaining.map(\.id), displayTitle: title)
                    autoIgnored += 1
                }
                return nil
            }
            if autoIgnored > 0 {
                ignoredGroups = ignoredStore.allIgnoredGroups()
            }
            selectedForDeletion.subtract(deletedPhotoIDs)

            statusMessage = "已将 \(deletedPhotoIDs.count) 张照片移至「最近删除」（30 天内可恢复），预计释放 \(ByteFormat.string(from: freedBytes))"
        } catch {
            errorMessage = error.localizedDescription
        }

        isDeleting = false
    }

    // MARK: - Permanent Ignore Management

    public func ignoreGroupPermanently(_ group: SimilarPhotoGroup) {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        let title = "\(group.photos.count) 张相似（\(formatter.string(from: group.captureDate))）"
        ignoredStore.ignoreGroup(photoIDs: group.photos.map(\.id), displayTitle: title)
        ignoredGroups = ignoredStore.allIgnoredGroups()

        for photo in group.photos {
            selectedForDeletion.remove(photo.id)
        }
        similarGroups.removeAll { $0.id == group.id }
        statusMessage = "已将该组标记为「不再提示」，后续扫描将自动跳过"
    }

    public func restoreIgnoredGroup(id: String) {
        ignoredStore.removeIgnoredGroup(id: id)
        ignoredGroups = ignoredStore.allIgnoredGroups()
        statusMessage = "已恢复该照片组，重新扫描后将再次显示"
    }

    public func clearAllIgnoredGroups() {
        ignoredStore.clearAll()
        ignoredGroups = []
        statusMessage = "已清空所有忽略记录，重新扫描后将再次显示"
    }

    private func sortGroupsForReview() {
        similarGroups.sort { lhs, rhs in
            if lhs.isAILowConfidence != rhs.isAILowConfidence {
                return lhs.isAILowConfidence && !rhs.isAILowConfidence
            }
            if lhs.captureDate != rhs.captureDate {
                return lhs.captureDate > rhs.captureDate
            }
            return lhs.reclaimableBytes > rhs.reclaimableBytes
        }
    }
}
