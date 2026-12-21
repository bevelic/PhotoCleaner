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
    public let cleanupHistoryStore: CleanupHistoryStore

    // MARK: - Appearance & Localization

    public var theme: AppThemePreset = .midnightDark
    public var accentChoice: AppAccentChoice = .dynamic
    public var enableLiquidGlass: Bool = true
    public var toastStylePreset: ToastStylePreset = .liquidGlass
    public var toastDurationSeconds: Double = 3.0
    public var appLanguage: AppLanguage = L10n.currentLanguage
    public var languageRefreshID: Int = 0

    public var appearance: CleanerAppearance {
        CleanerAppearance(
            theme: theme,
            accentChoice: accentChoice,
            enableLiquidGlass: enableLiquidGlass,
            toastStyle: toastStylePreset,
            toastDuration: toastDurationSeconds
        )
    }

    // MARK: - Photo Library & Multi-Category Scan State

    public var authStatus: PhotoLibraryAuthStatus = .notDetermined
    public var scanOptions = PhotoScanOptions()
    public var availableAlbums: [PhotoAlbumOption] = []
    public var activeTab: PhotoCleanupTab = .similar

    public var aiProfiles: [PhotoAIProfile] = []
    public var activeAIProfileID: UUID?

    public var similarGroups: [SimilarPhotoGroup] = []
    public var screenshots: [PhotoItem] = []
    public var blurryPhotos: [PhotoItem] = []
    public var largeVideos: [PhotoItem] = []

    public var ignoredGroups: [IgnoredPhotoGroupRecord] = []
    public var ignoredItems: [IgnoredPhotoItemRecord] = []
    public var cleanupHistory: [CleanupHistoryRecord] = []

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

    public var sessionTokenUsage = PhotoTokenUsage(promptTokens: 0, completionTokens: 0, totalTokens: 0)
    public var pendingAIBatchEstimate: PhotoAIBatchEstimate?
    public var pendingAIForceReanalyze = false
    public var showAIEstimateConfirm = false

    public var showAISettings = false
    public var showAppSettings = false
    public var showDeleteConfirm = false

    private var scanCancelFlag: CancelFlag?
    private var aiCancelFlag: CancelFlag?

    private static let resolutionDefaultsKey = "PhotoCleaner.analysisMaxPixelDimension"
    private static let themeDefaultsKey = "PhotoCleaner.appThemePreset"
    private static let accentDefaultsKey = "PhotoCleaner.appAccentChoice"
    private static let liquidGlassDefaultsKey = "PhotoCleaner.enableLiquidGlass"
    private static let toastStyleDefaultsKey = "PhotoCleaner.toastStylePreset"
    private static let toastDurationDefaultsKey = "PhotoCleaner.toastDurationSeconds"

    public init(
        engine: PhotoCleanerEngine = PhotoCleanerEngine(),
        profileStore: PhotoAIProfileStore = PhotoAIProfileStore(),
        ignoredStore: PhotoIgnoredGroupsStore = PhotoIgnoredGroupsStore(),
        cleanupHistoryStore: CleanupHistoryStore = CleanupHistoryStore()
    ) {
        self.engine = engine
        self.profileStore = profileStore
        self.ignoredStore = ignoredStore
        self.cleanupHistoryStore = cleanupHistoryStore
        self.aiProfiles = profileStore.allProfiles()
        self.activeAIProfileID = profileStore.activeProfile()?.id
        self.ignoredGroups = ignoredStore.allIgnoredGroups()
        self.ignoredItems = ignoredStore.allIgnoredItems()
        self.cleanupHistory = cleanupHistoryStore.allRecords()
        self.authStatus = engine.sourceService.photoLibraryAuthorizationStatus()

        if let rawTheme = UserDefaults.standard.string(forKey: Self.themeDefaultsKey),
           let parsedTheme = AppThemePreset(rawValue: rawTheme) {
            self.theme = parsedTheme
        }
        if let rawAccent = UserDefaults.standard.string(forKey: Self.accentDefaultsKey),
           let parsedAccent = AppAccentChoice(rawValue: rawAccent) {
            self.accentChoice = parsedAccent
        }
        if UserDefaults.standard.object(forKey: Self.liquidGlassDefaultsKey) != nil {
            self.enableLiquidGlass = UserDefaults.standard.bool(forKey: Self.liquidGlassDefaultsKey)
        }
        if let rawToastStyle = UserDefaults.standard.string(forKey: Self.toastStyleDefaultsKey),
           let parsedToastStyle = ToastStylePreset(rawValue: rawToastStyle) {
            self.toastStylePreset = parsedToastStyle
        }
        let savedDuration = UserDefaults.standard.double(forKey: Self.toastDurationDefaultsKey)
        self.toastDurationSeconds = savedDuration >= 1.5 ? savedDuration : 3.0

        if UserDefaults.standard.object(forKey: Self.resolutionDefaultsKey) != nil {
            let savedDim = UserDefaults.standard.integer(forKey: Self.resolutionDefaultsKey)
            var opts = PhotoScanOptions()
            opts.analysisResolutionPreset = PhotoAnalysisResolutionPreset.closest(to: savedDim)
            self.scanOptions = opts
        }
    }

    // MARK: - Appearance & Language Setters

    public func setTheme(_ preset: AppThemePreset) {
        theme = preset
        UserDefaults.standard.set(preset.rawValue, forKey: Self.themeDefaultsKey)
    }

    public func setAccentChoice(_ choice: AppAccentChoice) {
        accentChoice = choice
        UserDefaults.standard.set(choice.rawValue, forKey: Self.accentDefaultsKey)
    }

    public func setEnableLiquidGlass(_ enabled: Bool) {
        enableLiquidGlass = enabled
        UserDefaults.standard.set(enabled, forKey: Self.liquidGlassDefaultsKey)
    }

    public func setToastStylePreset(_ style: ToastStylePreset) {
        toastStylePreset = style
        UserDefaults.standard.set(style.rawValue, forKey: Self.toastStyleDefaultsKey)
    }

    public func setToastDurationSeconds(_ seconds: Double) {
        toastDurationSeconds = max(1.5, seconds)
        UserDefaults.standard.set(toastDurationSeconds, forKey: Self.toastDurationDefaultsKey)
    }

    public func setAppLanguage(_ language: AppLanguage) {
        appLanguage = language
        L10n.currentLanguage = language
        languageRefreshID += 1
    }

    // MARK: - Computed Properties

    public var activeAIProfile: PhotoAIProfile? {
        if let id = activeAIProfileID, let match = aiProfiles.first(where: { $0.id == id }) {
            return match
        }
        return aiProfiles.first
    }

    public var totalIgnoredCount: Int {
        ignoredGroups.count + ignoredItems.count
    }

    public var allScannedItemsByID: [String: PhotoItem] {
        var map: [String: PhotoItem] = [:]
        for group in similarGroups {
            for photo in group.photos {
                map[photo.id] = photo
            }
        }
        for item in screenshots { map[item.id] = item }
        for item in blurryPhotos { map[item.id] = item }
        for item in largeVideos { map[item.id] = item }
        return map
    }

    public var totalReclaimableBytes: Int64 {
        let similarBytes = similarGroups.reduce(Int64(0)) { $0 + $1.reclaimableBytes }
        let screenshotBytes = screenshots.reduce(Int64(0)) { $0 + $1.fileSize }
        let blurryBytes = blurryPhotos.reduce(Int64(0)) { $0 + $1.fileSize }
        let videoBytes = largeVideos.reduce(Int64(0)) { $0 + $1.fileSize }
        return similarBytes + screenshotBytes + blurryBytes + videoBytes
    }

    public var currentTabReclaimableBytes: Int64 {
        switch activeTab {
        case .similar:
            return similarGroups.reduce(0) { $0 + $1.reclaimableBytes }
        case .screenshots:
            return screenshots.reduce(0) { $0 + $1.fileSize }
        case .blurry:
            return blurryPhotos.reduce(0) { $0 + $1.fileSize }
        case .largeVideos:
            return largeVideos.reduce(0) { $0 + $1.fileSize }
        case .ignored:
            return 0
        }
    }

    public func itemCount(for tab: PhotoCleanupTab) -> Int {
        switch tab {
        case .similar: return similarGroups.count
        case .screenshots: return screenshots.count
        case .blurry: return blurryPhotos.count
        case .largeVideos: return largeVideos.count
        case .ignored: return totalIgnoredCount
        }
    }

    public var selectedDeletionBytes: Int64 {
        let lookup = allScannedItemsByID
        return selectedForDeletion.reduce(Int64(0)) { total, id in
            total + (lookup[id]?.fileSize ?? 0)
        }
    }

    public var analyzedGroupCount: Int {
        similarGroups.filter { $0.aiResult != nil }.count
    }

    public var lowConfidenceGroupCount: Int {
        similarGroups.filter(\.isAILowConfidence).count
    }

    public var totalHistoryFreedBytes: Int64 {
        cleanupHistory.reduce(0) { $0 + $1.freedBytes }
    }

    public var totalHistoryCleanedItems: Int {
        cleanupHistory.reduce(0) { $0 + $1.itemCount }
    }

    public var selectedAlbumTitle: String {
        guard let id = scanOptions.albumIdentifier,
              let album = availableAlbums.first(where: { $0.id == id }) else {
            return L10n.t("全部照片", "All Photos")
        }
        return album.title
    }

    // MARK: - Authorization & Albums

    public func refreshAuthStatus() {
        authStatus = engine.sourceService.photoLibraryAuthorizationStatus()
    }

    public func requestPhotoLibraryPermission() async {
        authStatus = await engine.sourceService.requestPhotoLibraryAuthorization()
        if authStatus.canReadPhotos {
            await preloadPhotoAlbums()
        }
    }

    public func preloadPhotoAlbums() async {
        refreshAuthStatus()
        guard authStatus.canReadPhotos else { return }
        availableAlbums = await engine.sourceService.fetchPhotoAlbums()
        if let selected = scanOptions.albumIdentifier,
           !availableAlbums.contains(where: { $0.id == selected }) {
            scanOptions.albumIdentifier = nil
        }
    }

    // MARK: - Profile & Options Management

    public func setActiveAIProfile(_ id: UUID, notify: Bool = false) {
        activeAIProfileID = id
        profileStore.setActiveProfile(id: id)
        if let profile = activeAIProfile {
            for idx in similarGroups.indices {
                similarGroups[idx].aiResult = engine.cacheStore.result(for: similarGroups[idx].id, model: profile.model)
                similarGroups[idx].aiError = nil
            }
            sortGroupsForReview()
            if notify {
                statusMessage = L10n.t("已切换识图模型为「\(profile.name)」", "Switched vision model to \"\(profile.name)\"")
            }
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
        statusMessage = L10n.t("已清空本地 AI 选片缓存", "Cleared local AI analysis cache")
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
            detail: L10n.t("正在连接系统照片图库（含 iCloud）…", "Connecting to Photos Library (incl. iCloud)…")
        )

        refreshAuthStatus()
        if authStatus == .notDetermined {
            await requestPhotoLibraryPermission()
        }

        if authStatus.canReadPhotos && availableAlbums.isEmpty {
            availableAlbums = await engine.sourceService.fetchPhotoAlbums()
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
                screenshots = outcome.screenshots.filter { !ignoredStore.isItemIgnored(id: $0.id) }
                blurryPhotos = outcome.blurryPhotos.filter { !ignoredStore.isItemIgnored(id: $0.id) }
                largeVideos = outcome.largeVideos.filter { !ignoredStore.isItemIgnored(id: $0.id) }
                sortGroupsForReview()
                selectedForDeletion = []
                hasScanned = true
                if similarGroups.contains(where: { $0.aiResult != nil }) {
                    applyRecommendations(aiOnly: true)
                }
                statusMessage = L10n.t(
                    "扫描完成：\(similarGroups.count) 组相似 · \(screenshots.count) 张截图 · \(blurryPhotos.count) 张模糊 · \(largeVideos.count) 个大视频",
                    "Scan complete: \(similarGroups.count) similar · \(screenshots.count) screenshots · \(blurryPhotos.count) blurry · \(largeVideos.count) videos"
                )
            } else {
                statusMessage = L10n.t("已取消扫描", "Scan cancelled")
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

    // MARK: - AI Analysis & Pre-flight Token Estimation

    public func requestAnalyzeAllGroupsWithAI(forceReanalyze: Bool = false) {
        guard !isAnalyzingWithAI, !similarGroups.isEmpty else { return }
        guard let profile = activeAIProfile else {
            showAISettings = true
            return
        }

        let key = profileStore.apiKey(for: profile.id)
        if profile.apiProtocol.requiresAPIKey && !profile.isLocalEndpoint && key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errorMessage = L10n.t("请先为「\(profile.name)」填写 API Key。", "Please enter an API Key for \"\(profile.name)\" first.")
            showAISettings = true
            return
        }

        let estimate = engine.estimateAIBatch(
            groups: similarGroups,
            profile: profile,
            options: scanOptions,
            forceReanalyze: forceReanalyze
        )
        if estimate.pendingGroups == 0 {
            Task { await analyzeAllGroupsWithAI(forceReanalyze: forceReanalyze) }
            return
        }

        pendingAIBatchEstimate = estimate
        pendingAIForceReanalyze = forceReanalyze
        showAIEstimateConfirm = true
    }

    public func analyzeAllGroupsWithAI(forceReanalyze: Bool = false) async {
        guard !isAnalyzingWithAI, !similarGroups.isEmpty else { return }
        guard let profile = activeAIProfile else {
            showAISettings = true
            return
        }

        let key = profileStore.apiKey(for: profile.id)
        if profile.apiProtocol.requiresAPIKey && !profile.isLocalEndpoint && key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errorMessage = L10n.t("请先为「\(profile.name)」填写 API Key。", "Please enter an API Key for \"\(profile.name)\" first.")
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
                    if let usage = result.tokenUsage {
                        self.recordTokenUsage(usage)
                    }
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
            statusMessage = L10n.t(
                "AI 选片完成：已分析 \(analyzed) / \(similarGroups.count) 组，其中 \(lowConf) 组分差较小未自动勾选（已置顶），请人工确认。",
                "AI complete: analyzed \(analyzed)/\(similarGroups.count) groups. \(lowConf) close-score groups pinned for manual review."
            )
        } else {
            statusMessage = L10n.t(
                "AI 选片完成：已分析 \(analyzed) / \(similarGroups.count) 组，并自动保留每组最佳照片。",
                "AI complete: analyzed \(analyzed)/\(similarGroups.count) groups and kept the best photo in each."
            )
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
            errorMessage = L10n.t("请先为「\(profile.name)」填写 API Key。", "Please enter an API Key for \"\(profile.name)\" first.")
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
            if let usage = result.tokenUsage {
                recordTokenUsage(usage)
            }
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

    private func recordTokenUsage(_ usage: PhotoTokenUsage) {
        sessionTokenUsage = PhotoTokenUsage(
            promptTokens: sessionTokenUsage.promptTokens + usage.promptTokens,
            completionTokens: sessionTokenUsage.completionTokens + usage.completionTokens,
            totalTokens: sessionTokenUsage.totalTokens + usage.totalTokens
        )
    }

    // MARK: - Selection & Deletion

    public func toggleDeletion(for photoID: String) {
        if selectedForDeletion.contains(photoID) {
            selectedForDeletion.remove(photoID)
        } else {
            selectedForDeletion.insert(photoID)
        }
    }

    public func selectAll(in items: [PhotoItem]) {
        for item in items {
            selectedForDeletion.insert(item.id)
        }
    }

    public func deselectAll(in items: [PhotoItem]) {
        for item in items {
            selectedForDeletion.remove(item.id)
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
        let lookup = allScannedItemsByID
        let selectedItems = selectedForDeletion.compactMap { lookup[$0] }
        guard !selectedItems.isEmpty, !isDeleting else { return }

        isDeleting = true
        errorMessage = nil
        let ids = Array(Set(selectedItems.map(\.localIdentifier)))

        do {
            let deletedLocalIDs = Set(try await engine.sourceService.deletePhotoLibraryAssets(localIdentifiers: ids))
            let deletedItems = selectedItems.filter { deletedLocalIDs.contains($0.localIdentifier) }
            let deletedPhotoIDs = Set(deletedItems.map(\.id))
            let freedBytes = deletedItems.reduce(Int64(0)) { $0 + $1.fileSize }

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
            screenshots.removeAll { deletedPhotoIDs.contains($0.id) }
            blurryPhotos.removeAll { deletedPhotoIDs.contains($0.id) }
            largeVideos.removeAll { deletedPhotoIDs.contains($0.id) }

            if autoIgnored > 0 {
                ignoredGroups = ignoredStore.allIgnoredGroups()
            }
            selectedForDeletion.subtract(deletedPhotoIDs)

            if !deletedPhotoIDs.isEmpty {
                let record = CleanupHistoryRecord(
                    category: activeTab.title,
                    itemCount: deletedPhotoIDs.count,
                    freedBytes: freedBytes,
                    modeTitle: L10n.t("移入最近删除", "Recently Deleted"),
                    sampleItems: deletedItems.map(\.filename)
                )
                cleanupHistoryStore.append(record)
                cleanupHistory = cleanupHistoryStore.allRecords()
            }

            statusMessage = L10n.t(
                "已将 \(deletedPhotoIDs.count) 项移至「最近删除」（30 天内可恢复），预计释放 \(ByteFormat.string(from: freedBytes))",
                "Moved \(deletedPhotoIDs.count) items to Recently Deleted (recoverable for 30 days), freeing ~\(ByteFormat.string(from: freedBytes))"
            )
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
        statusMessage = L10n.t("已将该组标记为「不再提示」，后续扫描将自动跳过", "Group permanently ignored for future scans")
    }

    public func ignorePhotoPermanently(_ item: PhotoItem) {
        ignoredStore.ignoreItem(id: item.id, displayName: item.filename)
        ignoredItems = ignoredStore.allIgnoredItems()
        selectedForDeletion.remove(item.id)
        screenshots.removeAll { $0.id == item.id }
        blurryPhotos.removeAll { $0.id == item.id }
        largeVideos.removeAll { $0.id == item.id }
        statusMessage = L10n.t("已将「\(item.filename)」标记为「不再提示」", "Permanently ignored \"\(item.filename)\"")
    }

    public func restoreIgnoredGroup(id: String) {
        ignoredStore.removeIgnoredGroup(id: id)
        ignoredGroups = ignoredStore.allIgnoredGroups()
        statusMessage = L10n.t("已恢复该照片组，重新扫描后将再次显示", "Restored ignored group; it will appear on next scan")
    }

    public func restoreIgnoredItem(id: String) {
        ignoredStore.removeIgnoredItem(id: id)
        ignoredItems = ignoredStore.allIgnoredItems()
        statusMessage = L10n.t("已恢复该媒体项，重新扫描后将再次显示", "Restored ignored item; it will appear on next scan")
    }

    public func clearAllIgnored() {
        ignoredStore.clearAll()
        ignoredGroups = []
        ignoredItems = []
        statusMessage = L10n.t("已清空所有忽略记录，重新扫描后将再次显示", "Cleared all ignored items")
    }

    // MARK: - Cleanup History

    public func clearCleanupHistory() {
        cleanupHistoryStore.clearAll()
        cleanupHistory = []
        statusMessage = L10n.t("已清空历史清理记录", "Cleared cleanup history")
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
