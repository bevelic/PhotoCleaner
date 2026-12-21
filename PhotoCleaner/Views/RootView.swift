import SwiftUI

private struct IgnoredPreviewToken: Identifiable {
    let id: String
}

struct RootView: View {
    @Bindable var store: PhotoCleanerStore
    @Environment(\.cleanerAppearance) private var appearance
    @Environment(\.scenePhase) private var scenePhase

    @State private var filterUnanalyzedOnly = false
    @State private var inspectingSinglePhoto: PhotoItem?
    @State private var previewingIgnoredPhoto: IgnoredPreviewToken?
    @State private var expandedIgnoredGroupIDs: Set<String> = []

    private var displayedGroups: [SimilarPhotoGroup] {
        if filterUnanalyzedOnly {
            return store.similarGroups.filter { $0.aiResult == nil }
        }
        return store.similarGroups
    }

    private var currentSingleItems: [PhotoItem] {
        switch store.activeTab {
        case .similar, .ignored: return []
        case .screenshots: return store.screenshots
        case .blurry: return store.blurryPhotos
        case .largeVideos: return store.largeVideos
        }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                CleanerCanvasBackground()

                ScrollView {
                    VStack(spacing: 16) {
                        heroCard

                        if let progress = store.scanProgress {
                            progressBanner(progress)
                        }

                        // Always show 5-category tab bar so Ignored subpage is reachable even before scanning
                        categoryTabStrip

                        if store.activeTab == .ignored {
                            ignoredSubpageSection
                        } else if !store.hasScanned && !store.isScanning {
                            emptyScanPrompt
                        } else if store.hasScanned && !store.isScanning {
                            switch store.activeTab {
                            case .similar:
                                if store.similarGroups.isEmpty {
                                    noItemsFoundCard(
                                        icon: "checkmark.seal.fill",
                                        title: L10n.t("未发现相似照片组", "No Similar Groups Found"),
                                        subtitle: L10n.t(
                                            "已扫描 \(store.totalScannedCount) 个项目。可尝试将「相似度」调为「宽松」后重新扫描。",
                                            "Scanned \(store.totalScannedCount) items. Try switching Similarity to Relaxed and scanning again."
                                        )
                                    )
                                } else {
                                    groupListSection
                                }

                            case .screenshots:
                                if store.screenshots.isEmpty {
                                    noItemsFoundCard(
                                        icon: "camera.viewfinder",
                                        title: L10n.t("未发现随手截图", "No Screenshots Found"),
                                        subtitle: L10n.t("当前筛选范围内没有需要整理的截图。", "No screenshots matched the current filters.")
                                    )
                                } else {
                                    singleCategoryGridSection(items: store.screenshots, tab: .screenshots)
                                }

                            case .blurry:
                                if store.blurryPhotos.isEmpty {
                                    noItemsFoundCard(
                                        icon: "aqi.medium",
                                        title: L10n.t("未发现模糊废片", "No Blurry Photos Found"),
                                        subtitle: L10n.t("已自动跳过收藏照片与截图，当前图库整体清晰度良好。", "Favorites and screenshots are skipped automatically.")
                                    )
                                } else {
                                    singleCategoryGridSection(items: store.blurryPhotos, tab: .blurry)
                                }

                            case .largeVideos:
                                if store.largeVideos.isEmpty {
                                    noItemsFoundCard(
                                        icon: "video.fill",
                                        title: L10n.t("未发现大视频与录屏", "No Large Videos Found"),
                                        subtitle: L10n.t(
                                            "当前阈值为 \(ByteFormat.string(from: store.scanOptions.largeVideoMinBytes))，可在「设置 → 通用设置」中调整。",
                                            "Current threshold is \(ByteFormat.string(from: store.scanOptions.largeVideoMinBytes)). Adjust it in Settings → General."
                                        )
                                    )
                                } else {
                                    singleCategoryGridSection(items: store.largeVideos, tab: .largeVideos)
                                }

                            case .ignored:
                                EmptyView()
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, store.selectedForDeletion.isEmpty ? 28 : 112)
                }

                if !store.selectedForDeletion.isEmpty {
                    floatingDeleteBar
                }
            }
            .overlay(alignment: .top) {
                if let err = store.errorMessage {
                    floatingToast(
                        message: err,
                        isError: true,
                        showSettingsButton: !store.authStatus.canReadPhotos,
                        onDismiss: { store.errorMessage = nil }
                    )
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.94)))
                } else if let msg = store.statusMessage {
                    floatingToast(
                        message: msg,
                        isError: false,
                        showSettingsButton: false,
                        onDismiss: { store.statusMessage = nil }
                    )
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.94)))
                }
            }
            .animation(.snappy, value: store.errorMessage)
            .animation(.snappy, value: store.statusMessage)
            .navigationTitle("PhotoCleaner")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !store.similarGroups.isEmpty || !store.selectedForDeletion.isEmpty {
                        Menu {
                            if !store.similarGroups.isEmpty {
                                Button(L10n.t("按 AI 推荐勾选其余待删", "Select AI Non-Best Photos")) {
                                    store.applyRecommendations(aiOnly: true)
                                }
                                Button(L10n.t("按 AI + 本机清晰度勾选全部", "Select All Recommended")) {
                                    store.applyRecommendations(aiOnly: false)
                                }
                                Divider()
                                Button(L10n.t("强制重新 AI 分析全部组", "Force Re-analyze All Groups")) {
                                    store.requestAnalyzeAllGroupsWithAI(forceReanalyze: true)
                                }
                                Button(L10n.t("清空 AI 分析缓存", "Clear AI Cache"), role: .destructive) {
                                    store.clearAICache()
                                }
                            }
                            if !store.selectedForDeletion.isEmpty {
                                Divider()
                                Button(L10n.t("清空全部勾选", "Clear Selection")) {
                                    store.selectedForDeletion.removeAll()
                                }
                            }
                        } label: {
                            Image(systemName: "wand.and.stars")
                        }
                        .disabled(store.isScanning || store.isAnalyzingWithAI)
                    }

                    Button {
                        store.showAppSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $store.showAISettings) {
                AISettingsView(store: store)
            }
            .sheet(isPresented: $store.showAppSettings) {
                AppSettingsView(store: store)
            }
            .fullScreenCover(item: $inspectingSinglePhoto) { photo in
                PhotoLightboxView(
                    photos: currentSingleItems.isEmpty ? [photo] : currentSingleItems,
                    initialPhotoID: photo.id,
                    store: store
                )
            }
            .fullScreenCover(item: $previewingIgnoredPhoto) { token in
                IgnoredPhotoPreviewView(
                    photoID: token.id,
                    loader: store.engine.imageLoader
                )
            }
            .alert(L10n.t("AI 批量选片用量预估", "AI Batch Usage Estimate"), isPresented: $store.showAIEstimateConfirm) {
                Button(L10n.t("取消", "Cancel"), role: .cancel) {}
                Button(L10n.t("开始分析", "Start Analysis")) {
                    let force = store.pendingAIForceReanalyze
                    Task { await store.analyzeAllGroupsWithAI(forceReanalyze: force) }
                }
            } message: {
                if let est = store.pendingAIBatchEstimate, let profile = store.activeAIProfile {
                    Text(L10n.t(
                        "模型：\(profile.name)（\(profile.model)）\n待分析：\(est.pendingGroups) 组（\(est.pendingPhotoCount) 张，已命中缓存 \(est.cachedGroups) 组）\n送审画质：\(est.resolutionLabel) · 预计上传约 \(ByteFormat.string(from: est.estimatedPayloadBytes))\n预估输入 Token：约 \(est.estimatedPromptTokens.formatted())",
                        "Model: \(profile.name) (\(profile.model))\nPending: \(est.pendingGroups) groups (\(est.pendingPhotoCount) photos, \(est.cachedGroups) cached)\nQuality: \(est.resolutionLabel) · Est. upload ~\(ByteFormat.string(from: est.estimatedPayloadBytes))\nEst. prompt tokens: ~\(est.estimatedPromptTokens.formatted())"
                    ))
                }
            }
            .alert(L10n.t("确认移至「最近删除」？", "Move to Recently Deleted?"), isPresented: $store.showDeleteConfirm) {
                Button(L10n.t("取消", "Cancel"), role: .cancel) {}
                Button(L10n.t("移至最近删除（\(store.selectedForDeletion.count) 项）", "Move to Recently Deleted (\(store.selectedForDeletion.count))"), role: .destructive) {
                    Task { await store.deleteSelectedPhotos() }
                }
            } message: {
                Text(L10n.t(
                    "选中的 \(store.selectedForDeletion.count) 项媒体（约 \(ByteFormat.string(from: store.selectedDeletionBytes))）将移入 Apple 照片「最近删除」，30 天内可随时恢复并同步 iCloud。",
                    "\(store.selectedForDeletion.count) selected items (~\(ByteFormat.string(from: store.selectedDeletionBytes))) will move to Apple Photos Recently Deleted and remain recoverable for 30 days."
                ))
            }
            .task {
                await store.preloadPhotoAlbums()
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    Task { await store.preloadPhotoAlbums() }
                }
            }
        }
    }

    // MARK: - Hero Summary & Action Card

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    BadgePill(
                        text: L10n.t("iCloud 图库 · \(store.authStatus.title)", "Photos · \(store.authStatus.title)"),
                        color: store.authStatus.canReadPhotos ? CleanerTheme.brandEmerald : CleanerTheme.brandAmber,
                        icon: store.authStatus.canReadPhotos ? "icloud.fill" : "lock.fill"
                    )

                    if store.hasScanned {
                        Text(ByteFormat.string(from: store.totalReclaimableBytes))
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(appearance.resolvedAccent)
                            .monospacedDigit()
                            .padding(.top, 2)
                        Text(L10n.t(
                            "已扫 \(store.totalScannedCount) 项 · \(store.similarGroups.count) 组相似 · AI 已析 \(store.analyzedGroupCount) 组",
                            "Scanned \(store.totalScannedCount) · \(store.similarGroups.count) groups · AI \(store.analyzedGroupCount)"
                        ))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                        if store.sessionTokenUsage.totalTokens > 0 {
                            Text(L10n.t(
                                "本次会话 Token：\(store.sessionTokenUsage.totalTokens.formatted())（入 \(store.sessionTokenUsage.promptTokens.formatted()) / 出 \(store.sessionTokenUsage.completionTokens.formatted())）",
                                "Session Tokens: \(store.sessionTokenUsage.totalTokens.formatted()) (in \(store.sessionTokenUsage.promptTokens.formatted()) / out \(store.sessionTokenUsage.completionTokens.formatted()))"
                            ))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.tertiary)
                        }
                    } else {
                        Text(L10n.t("AI 智能照片清理", "AI Photo Cleaner"))
                            .font(.title3.weight(.bold))
                            .padding(.top, 4)
                        Text(L10n.t("相似连拍、随手截图、模糊废片与大视频一站整理", "Similar bursts, screenshots, blurry shots & large videos in one place"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 4)

                // Quick Vision Model Switcher Menu (with aligned circle indicators)
                Menu {
                    if store.aiProfiles.isEmpty {
                        Text(L10n.t("尚未配置识图模型", "No vision models configured"))
                    } else {
                        Section(L10n.t("切换已配置模型", "Switch Configured Model")) {
                            ForEach(store.aiProfiles) { profile in
                                let isActive = profile.id == store.activeAIProfile?.id
                                Button {
                                    store.setActiveAIProfile(profile.id, notify: true)
                                } label: {
                                    Label(
                                        "\(profile.name) · \(profile.model)",
                                        systemImage: isActive ? "circle.inset.filled" : "circle"
                                    )
                                }
                            }
                        }
                    }

                    Divider()

                    Button {
                        store.showAISettings = true
                    } label: {
                        Label(L10n.t("配置模型…", "Configure Models…"), systemImage: "slider.horizontal.3")
                    }
                } label: {
                    VStack(alignment: .trailing, spacing: 2) {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles.rectangle.stack")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(appearance.resolvedAccent)
                            Text(store.activeAIProfile?.name ?? L10n.t("配置模型", "Models"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 8.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                        Text(store.scanOptions.analysisResolutionPreset.shortTitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(appearance.theme.controlFillColor, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(appearance.theme.controlBorderColor, lineWidth: 1)
                    )
                }
            }

            // Unified High-Contrast Filter Pickers (Album, Date Range, Similarity, Time Window)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    // Album Picker
                    Menu {
                        Button {
                            store.scanOptions.albumIdentifier = nil
                        } label: {
                            Label(
                                L10n.t("全部照片", "All Photos"),
                                systemImage: store.scanOptions.albumIdentifier == nil ? "circle.inset.filled" : "circle"
                            )
                        }
                        if !store.availableAlbums.isEmpty {
                            Divider()
                            ForEach(store.availableAlbums) { album in
                                Button {
                                    store.scanOptions.albumIdentifier = album.id
                                } label: {
                                    Label(
                                        "\(album.title) (\(album.assetCount))",
                                        systemImage: store.scanOptions.albumIdentifier == album.id ? "circle.inset.filled" : "circle"
                                    )
                                }
                            }
                        }
                    } label: {
                        filterPill(icon: "rectangle.stack", text: store.selectedAlbumTitle)
                    }
                    .disabled(store.isScanning)

                    // Date Range Picker
                    Menu {
                        ForEach(PhotoDateRangeFilter.allCases) { range in
                            Button {
                                store.scanOptions.dateRange = range
                            } label: {
                                Label(
                                    range.title,
                                    systemImage: store.scanOptions.dateRange == range ? "circle.inset.filled" : "circle"
                                )
                            }
                        }
                    } label: {
                        filterPill(icon: "calendar", text: store.scanOptions.dateRange.title)
                    }
                    .disabled(store.isScanning)

                    // Similarity Picker
                    Menu {
                        ForEach(PhotoSimilarityPreset.allCases) { preset in
                            Button {
                                store.scanOptions.similarityPreset = preset
                            } label: {
                                Label(
                                    preset.rawValue,
                                    systemImage: store.scanOptions.similarityPreset == preset ? "circle.inset.filled" : "circle"
                                )
                            }
                        }
                    } label: {
                        filterPill(icon: "square.stack.3d.up", text: L10n.t("相似度：\(store.scanOptions.similarityPreset.shortTitle)", "Match: \(store.scanOptions.similarityPreset.shortTitle)"))
                    }
                    .disabled(store.isScanning)

                    // Time Window Picker
                    Menu {
                        ForEach(PhotoTimeWindowOption.allCases) { window in
                            Button {
                                store.scanOptions.timeWindow = window
                            } label: {
                                Label(
                                    window.title,
                                    systemImage: store.scanOptions.timeWindow == window ? "circle.inset.filled" : "circle"
                                )
                            }
                        }
                    } label: {
                        filterPill(icon: "clock", text: store.scanOptions.timeWindow.title)
                    }
                    .disabled(store.isScanning)
                }
            }

            // Primary Action Buttons
            HStack(spacing: 10) {
                Button {
                    if store.activeTab == .ignored {
                        store.activeTab = .similar
                    }
                    Task { await store.scanPhotos() }
                } label: {
                    Label(
                        store.hasScanned ? L10n.t("重新扫描", "Rescan") : L10n.t("开始扫描", "Start Scan"),
                        systemImage: "magnifyingglass"
                    )
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .foregroundStyle(.white)
                    .background(appearance.heroGradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .disabled(store.isScanning || store.isAnalyzingWithAI)

                if !store.similarGroups.isEmpty {
                    Button {
                        store.activeTab = .similar
                        store.requestAnalyzeAllGroupsWithAI(forceReanalyze: false)
                    } label: {
                        Label(L10n.t("AI 一键挑最佳", "AI Pick Best"), systemImage: "sparkles")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .foregroundStyle(.white)
                            .background(CleanerTheme.aiGradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .disabled(store.isScanning || store.isAnalyzingWithAI)
                }
            }
        }
        .padding(16)
        .cleanerCard(cornerRadius: 18)
    }

    private func filterPill(icon: String, text: String) -> some View {
        HStack(spacing: 4.5) {
            Image(systemName: icon)
                .foregroundStyle(.secondary)
            Text(text)
                .foregroundStyle(.primary)
                .lineLimit(1)
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .font(.caption.weight(.medium))
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(appearance.theme.controlFillColor, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(appearance.theme.controlBorderColor, lineWidth: 1)
        )
    }

    // MARK: - 5-Category Tab Strip (Similar / Screenshots / Blurry / Videos / Ignored)

    private var categoryTabStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(PhotoCleanupTab.allCases) { tab in
                    let isSelected = store.activeTab == tab
                    let count = store.itemCount(for: tab)
                    Button {
                        withAnimation(.snappy) {
                            store.activeTab = tab
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tab.systemImage)
                                .font(.caption.weight(.semibold))
                            Text(tab.title)
                                .font(.caption.weight(.semibold))
                            if count > 0 {
                                Text("\(count)")
                                    .font(.caption2.weight(.bold).monospacedDigit())
                                    .padding(.horizontal, 5.5)
                                    .padding(.vertical, 1.5)
                                    .background(
                                        isSelected ? Color.white.opacity(0.24) : Color.primary.opacity(0.09),
                                        in: Capsule()
                                    )
                            }
                        }
                        .foregroundStyle(isSelected ? .white : .primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(appearance.resolvedAccent)
                                    .shadow(color: appearance.resolvedAccent.opacity(0.32), radius: 6, y: 2)
                            } else {
                                Capsule()
                                    .fill(appearance.theme.controlFillColor)
                                    .overlay(Capsule().strokeBorder(appearance.theme.controlBorderColor, lineWidth: 1))
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - 5th Subpage: Ignored Photos & Groups with Aspect-Fit Thumbnails

    private var ignoredSubpageSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if store.ignoredGroups.isEmpty && store.ignoredItems.isEmpty {
                noItemsFoundCard(
                    icon: "eye.slash",
                    title: L10n.t("暂无已忽略记录", "No Ignored Items"),
                    subtitle: L10n.t(
                        "点击「不再提示」或在相似组中删除部分并保留多张照片后，记录会以缩略图方式展示在这里，随时可一键恢复扫描。",
                        "Groups or photos you mark as Ignored appear here with thumbnails and can be restored anytime."
                    )
                )
            } else {
                HStack {
                    Text(L10n.t("已忽略（\(store.totalIgnoredCount) 项）", "Ignored (\(store.totalIgnoredCount))"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(L10n.t("全部恢复", "Restore All"), role: .destructive) {
                        withAnimation(.snappy) {
                            store.clearAllIgnored()
                        }
                    }
                    .font(.caption.weight(.semibold))
                }

                if !store.ignoredGroups.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L10n.t("已忽略照片组（\(store.ignoredGroups.count)）", "Ignored Groups (\(store.ignoredGroups.count))"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        ForEach(store.ignoredGroups) { record in
                            let isExpanded = expandedIgnoredGroupIDs.contains(record.id)
                            let visiblePhotoIDs = isExpanded ? record.photoIDs : Array(record.photoIDs.prefix(6))
                            let hiddenCount = max(0, record.photoIDs.count - visiblePhotoIDs.count)

                            VStack(alignment: .leading, spacing: 10) {
                                HStack(alignment: .center, spacing: 8) {
                                    Image(systemName: "checkmark.shield.fill")
                                        .foregroundStyle(CleanerTheme.brandEmerald)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(record.displayTitle)
                                            .font(.subheadline.weight(.semibold))
                                            .lineLimit(1)
                                        Text(L10n.t(
                                            "\(record.photoIDs.count) 张照片 · \(record.createdAt.formatted(date: .abbreviated, time: .shortened))",
                                            "\(record.photoIDs.count) photos · \(record.createdAt.formatted(date: .abbreviated, time: .shortened))"
                                        ))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button(L10n.t("恢复", "Restore")) {
                                        withAnimation(.snappy) {
                                            store.restoreIgnoredGroup(id: record.id)
                                        }
                                    }
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(appearance.theme.controlFillColor, in: Capsule())
                                    .overlay(Capsule().strokeBorder(appearance.theme.controlBorderColor, lineWidth: 1))
                                    .buttonStyle(.plain)
                                }

                                // 96x96 aspect-fit thumbnail strip with +N expand & tap-to-preview
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(visiblePhotoIDs, id: \.self) { photoID in
                                            Button {
                                                previewingIgnoredPhoto = IgnoredPreviewToken(id: photoID)
                                            } label: {
                                                AsyncPhotoIDThumbnail(
                                                    photoID: photoID,
                                                    maxDimension: 220,
                                                    loader: store.engine.imageLoader
                                                )
                                                .frame(width: 96, height: 96)
                                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                        .strokeBorder(appearance.theme.cardBorderColor, lineWidth: 1)
                                                )
                                            }
                                            .buttonStyle(.plain)
                                        }

                                        if hiddenCount > 0 {
                                            Button {
                                                withAnimation(.snappy) {
                                                    _ = expandedIgnoredGroupIDs.insert(record.id)
                                                }
                                            } label: {
                                                VStack(spacing: 4) {
                                                    Text("+\(hiddenCount)")
                                                        .font(.headline.weight(.bold).monospacedDigit())
                                                    Text(L10n.t("展开全部", "Show All"))
                                                        .font(.caption2)
                                                }
                                                .foregroundStyle(appearance.resolvedAccent)
                                                .frame(width: 78, height: 96)
                                                .background(appearance.resolvedAccent.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                        .strokeBorder(appearance.resolvedAccent.opacity(0.30), lineWidth: 1)
                                                )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                            .padding(12)
                            .cleanerCard(cornerRadius: 16)
                        }
                    }
                }

                if !store.ignoredItems.isEmpty {
                    let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L10n.t("已忽略单项媒体（\(store.ignoredItems.count)）", "Ignored Single Items (\(store.ignoredItems.count))"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(store.ignoredItems) { record in
                                VStack(alignment: .leading, spacing: 8) {
                                    Button {
                                        previewingIgnoredPhoto = IgnoredPreviewToken(id: record.id)
                                    } label: {
                                        AsyncPhotoIDThumbnail(
                                            photoID: record.id,
                                            maxDimension: 320,
                                            loader: store.engine.imageLoader
                                        )
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 132)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    }
                                    .buttonStyle(.plain)

                                    Text(record.displayName)
                                        .font(.caption.weight(.medium))
                                        .lineLimit(1)
                                        .truncationMode(.middle)

                                    HStack {
                                        Text(record.createdAt.formatted(date: .abbreviated, time: .omitted))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Button(L10n.t("恢复", "Restore")) {
                                            withAnimation(.snappy) {
                                                store.restoreIgnoredItem(id: record.id)
                                            }
                                        }
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(appearance.resolvedAccent)
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(9)
                                .cleanerCard(cornerRadius: 14)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Customizable Floating HUD Toast (4 Styles, Clean Auto-Dismiss without Countdown Digits)

    private func floatingToast(
        message: String,
        isError: Bool,
        showSettingsButton: Bool,
        onDismiss: @escaping () -> Void
    ) -> some View {
        let tint = isError ? CleanerTheme.brandCoral : CleanerTheme.brandCyan
        let isSingleLine = !showSettingsButton && message.count <= 26

        return HStack(spacing: 9) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.20))
                    .frame(width: 24, height: 24)
                Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
            }

            Text(message)
                .font(.caption.weight(.medium))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            if showSettingsButton {
                Button(L10n.t("去设置", "Settings")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .font(.caption.weight(.semibold))
            }

            ToastCloseButton(action: onDismiss)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlassToast(tint: tint, isCapsule: isSingleLine)
        .task(id: "\(isError)-\(message)-\(appearance.toastDuration)") {
            let duration = max(1.5, appearance.toastDuration)
            try? await Task.sleep(for: .seconds(duration))
            if !Task.isCancelled {
                withAnimation(.snappy) {
                    onDismiss()
                }
            }
        }
    }

    private func progressBanner(_ progress: PhotoScanProgress) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                ProgressView()
                Text(progress.detail.isEmpty ? progress.phase.title : progress.detail)
                    .font(.caption.weight(.semibold))
                    .lineLimit(2)
                Spacer()
                if progress.totalCount > 0 {
                    Text("\(progress.processedCount)/\(progress.totalCount)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            if progress.totalCount > 0 {
                ProgressView(value: progress.fractionCompleted)
                    .tint(appearance.resolvedAccent)
            }
            HStack {
                Spacer()
                Button(store.isAnalyzingWithAI ? L10n.t("暂停（已自动缓存）", "Pause (Cached)") : L10n.t("停止扫描", "Cancel Scan")) {
                    if store.isAnalyzingWithAI {
                        store.cancelAIAnalysis()
                    } else {
                        store.cancelScan()
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(CleanerTheme.brandCoral)
            }
        }
        .padding(14)
        .cleanerCard(cornerRadius: 14)
    }

    // MARK: - Empty States

    private var emptyScanPrompt: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.stack.fill")
                .font(.system(size: 42))
                .foregroundStyle(appearance.heroGradient)
            Text(L10n.t("全面清理相册冗余空间", "Clean Up Redundant Photos & Videos"))
                .font(.headline)
            Text(L10n.t(
                "一次扫描即可自动归类「相似连拍 / 随手截图 / 模糊废片 / 大视频」，支持按相簿与时间范围筛选，再由视觉大模型挑出表情最自然的一张。",
                "One scan detects similar bursts, screenshots, blurry shots, and large videos. Filter by album & date, then let your Vision LLM pick the best shot."
            ))
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .cleanerCard(cornerRadius: 16)
    }

    private func noItemsFoundCard(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 38))
                .foregroundStyle(CleanerTheme.brandEmerald)
            Text(title)
                .font(.headline)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .cleanerCard(cornerRadius: 16)
    }

    // MARK: - Similar Groups List

    private var groupListSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.t("相似照片组（\(displayedGroups.count)）", "Similar Groups (\(displayedGroups.count))"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    filterUnanalyzedOnly.toggle()
                } label: {
                    Label(L10n.t("仅看未分析", "Unanalyzed Only"), systemImage: filterUnanalyzedOnly ? "checkmark.circle.fill" : "circle")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(filterUnanalyzedOnly ? appearance.resolvedAccent : .secondary)
                }
                .buttonStyle(.plain)
            }

            LazyVStack(spacing: 10) {
                ForEach(displayedGroups) { group in
                    NavigationLink {
                        GroupDetailView(store: store, groupID: group.id)
                    } label: {
                        GroupListRowCard(
                            group: group,
                            selectedDeleteCount: group.photos.filter { store.selectedForDeletion.contains($0.id) }.count,
                            loader: store.engine.imageLoader
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Multi-Category Single Items Grid (Screenshots / Blurry / Large Videos)

    private func singleCategoryGridSection(items: [PhotoItem], tab: PhotoCleanupTab) -> some View {
        let totalBytes = items.reduce(Int64(0)) { $0 + $1.fileSize }
        let allSelected = !items.isEmpty && items.allSatisfy { store.selectedForDeletion.contains($0.id) }
        let gridColumns = [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12)
        ]

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(tab.title)（\(items.count)）· \(ByteFormat.string(from: totalBytes))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    withAnimation(.snappy) {
                        if allSelected {
                            store.deselectAll(in: items)
                        } else {
                            store.selectAll(in: items)
                        }
                    }
                } label: {
                    Text(allSelected ? L10n.t("取消全选", "Deselect All") : L10n.t("全选本类", "Select All"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(appearance.resolvedAccent)
                }
                .buttonStyle(.plain)
            }

            LazyVGrid(columns: gridColumns, spacing: 12) {
                ForEach(items) { item in
                    SingleMediaItemCard(
                        item: item,
                        tab: tab,
                        isSelected: store.selectedForDeletion.contains(item.id),
                        loader: store.engine.imageLoader,
                        onToggle: {
                            withAnimation(.snappy) {
                                store.toggleDeletion(for: item.id)
                            }
                        },
                        onInspect: {
                            inspectingSinglePhoto = item
                        },
                        onIgnore: {
                            withAnimation(.snappy) {
                                store.ignorePhotoPermanently(item)
                            }
                        }
                    )
                }
            }
        }
    }

    // MARK: - Liquid Glass Floating Bottom Delete Bar

    private var floatingDeleteBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.t("已勾选 \(store.selectedForDeletion.count) 项待清理", "\(store.selectedForDeletion.count) items selected"))
                    .font(.subheadline.weight(.semibold))
                Text(L10n.t("可释放 \(ByteFormat.string(from: store.selectedDeletionBytes)) · 移入最近删除", "Frees \(ByteFormat.string(from: store.selectedDeletionBytes)) · Recently Deleted"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                store.showDeleteConfirm = true
            } label: {
                if store.isDeleting {
                    ProgressView()
                        .tint(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                } else {
                    Text(L10n.t("移至最近删除", "Delete"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                }
            }
            .background(CleanerTheme.destructiveGradient, in: Capsule())
            .disabled(store.isDeleting)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .cleanerLiquidGlass(in: RoundedRectangle(cornerRadius: 20, style: .continuous), tint: appearance.resolvedAccent.opacity(0.06))
        .shadow(color: .black.opacity(0.20), radius: 16, y: 6)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}

// MARK: - Similar Group Row Card (Aspect-Fit Thumbnail)

private struct GroupListRowCard: View {
    let group: SimilarPhotoGroup
    let selectedDeleteCount: Int
    let loader: PhotoImageLoader

    @Environment(\.cleanerAppearance) private var appearance

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    var body: some View {
        HStack(spacing: 12) {
            if let first = group.photos.first {
                AsyncPhotoThumbnail(photo: first, maxDimension: 180, loader: loader)
                    .frame(width: 68, height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(L10n.t("\(group.photos.count) 张相似", "\(group.photos.count) similar"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    if group.isAILowConfidence {
                        BadgePill(text: L10n.t("需人工确认", "Review"), color: CleanerTheme.brandAmber)
                    } else if group.aiResult != nil {
                        BadgePill(text: L10n.t("AI 已选", "AI Picked"), color: CleanerTheme.brandEmerald)
                    } else if group.aiError != nil {
                        BadgePill(text: L10n.t("失败", "Error"), color: CleanerTheme.brandCoral)
                    }
                }

                Text(Self.dateFormatter.string(from: group.captureDate))
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                HStack(spacing: 6) {
                    Text(L10n.t("可省 \(ByteFormat.string(from: group.reclaimableBytes))", "Save \(ByteFormat.string(from: group.reclaimableBytes))"))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(appearance.resolvedAccent)
                    if selectedDeleteCount > 0 {
                        Text(L10n.t("· 已勾 \(selectedDeleteCount) 张", "· \(selectedDeleteCount) marked"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(12)
        .cleanerCard(
            cornerRadius: 16,
            isHighlighted: group.isAILowConfidence,
            highlightColor: CleanerTheme.brandAmber
        )
    }
}

// MARK: - Single Media Item Card (Screenshots / Blurry / Large Videos — Aspect-Fit)

private struct SingleMediaItemCard: View {
    let item: PhotoItem
    let tab: PhotoCleanupTab
    let isSelected: Bool
    let loader: PhotoImageLoader
    let onToggle: () -> Void
    let onInspect: () -> Void
    let onIgnore: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            AsyncPhotoThumbnail(photo: item, maxDimension: 420, loader: loader)
                .frame(maxWidth: .infinity)
                .frame(height: 164)
                .opacity(isSelected ? 0.62 : 1.0)
                .overlay(alignment: .topTrailing) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? CleanerTheme.brandCoral : .white)
                        .shadow(color: .black.opacity(0.45), radius: 3)
                        .padding(8)
                }
                .overlay(alignment: .bottomLeading) {
                    HStack(spacing: 4) {
                        if let dur = item.durationText {
                            Label(dur, systemImage: "play.fill")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2.5)
                                .background(Color.black.opacity(0.68), in: Capsule())
                        } else if tab == .blurry, let sharp = item.sharpnessScore {
                            Text(L10n.t("清晰度 \(Int(sharp.rounded()))", "Sharp \(Int(sharp.rounded()))"))
                                .font(.caption2.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2.5)
                                .background(CleanerTheme.brandAmber.opacity(0.85), in: Capsule())
                        }
                        if item.isCloudAsset {
                            Image(systemName: "icloud")
                                .font(.caption2)
                                .padding(4.5)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                    }
                    .padding(7)
                }
                .overlay(alignment: .bottomTrailing) {
                    Button(action: onInspect) {
                        Image(systemName: item.isVideo ? "play.circle.fill" : "arrow.up.left.and.arrow.down.right")
                            .font(.caption.weight(.semibold))
                            .padding(6)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .padding(7)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .onTapGesture(perform: onToggle)

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(ByteFormat.string(from: item.fileSize))
                        .font(.caption.weight(.semibold).monospacedDigit())
                    Spacer()
                    Text(item.resolutionText)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                Text(item.creationDate.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Divider().opacity(0.4)

            HStack {
                Button(action: onToggle) {
                    HStack(spacing: 4) {
                        Image(systemName: isSelected ? "trash.fill" : "checkmark.circle")
                        Text(isSelected ? L10n.t("待清理", "Delete") : L10n.t("勾选清理", "Select"))
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(isSelected ? CleanerTheme.brandCoral : .secondary)
                }
                .buttonStyle(.plain)

                Spacer()

                Button(action: onIgnore) {
                    Text(L10n.t("不再提示", "Ignore"))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(9)
        .cleanerCard(
            cornerRadius: 16,
            isHighlighted: isSelected,
            highlightColor: CleanerTheme.brandCoral
        )
    }
}
