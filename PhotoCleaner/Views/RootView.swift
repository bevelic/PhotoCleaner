import SwiftUI

struct RootView: View {
    @Bindable var store: PhotoCleanerStore
    @State private var filterUnanalyzedOnly = false
    @State private var showIgnoredSheet = false
    @State private var toastRemainingSeconds = 5

    private var displayedGroups: [SimilarPhotoGroup] {
        if filterUnanalyzedOnly {
            return store.similarGroups.filter { $0.aiResult == nil }
        }
        return store.similarGroups
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                ScrollView {
                    VStack(spacing: 16) {
                        heroCard

                        if let progress = store.scanProgress {
                            progressBanner(progress)
                        }

                        if !store.hasScanned && !store.isScanning {
                            emptyScanPrompt
                        } else if store.hasScanned && store.similarGroups.isEmpty && !store.isScanning {
                            noSimilarFoundCard
                        } else if !store.similarGroups.isEmpty {
                            groupListSection
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, store.selectedForDeletion.isEmpty ? 28 : 110)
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
            .background(Color(.systemGroupedBackground))
            .navigationTitle("PhotoCleaner")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !store.similarGroups.isEmpty {
                        Menu {
                            Button("按 AI 推荐勾选其余待删") {
                                store.applyRecommendations(aiOnly: true)
                            }
                            Button("按 AI + 本机清晰度勾选全部") {
                                store.applyRecommendations(aiOnly: false)
                            }
                            Divider()
                            Button("强制重新 AI 分析全部组") {
                                Task { await store.analyzeAllGroupsWithAI(forceReanalyze: true) }
                            }
                            Button("清空 AI 分析缓存", role: .destructive) {
                                store.clearAICache()
                            }
                            Divider()
                            Button("清空全部勾选") {
                                store.selectedForDeletion.removeAll()
                            }
                        } label: {
                            Image(systemName: "wand.and.stars")
                        }
                        .disabled(store.isScanning || store.isAnalyzingWithAI)
                    }

                    Button {
                        store.showAISettings = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                }
            }
            .sheet(isPresented: $store.showAISettings) {
                AISettingsView(store: store)
            }
            .sheet(isPresented: $showIgnoredSheet) {
                IgnoredPhotoGroupsSheet(store: store)
            }
            .alert("确认移至「最近删除」？", isPresented: $store.showDeleteConfirm) {
                Button("取消", role: .cancel) {}
                Button("移至最近删除（\(store.selectedForDeletion.count) 张）", role: .destructive) {
                    Task { await store.deleteSelectedPhotos() }
                }
            } message: {
                Text("选中的 \(store.selectedForDeletion.count) 张照片（约 \(ByteFormat.string(from: store.selectedDeletionBytes))）将移入 Apple 照片「最近删除」，30 天内可随时恢复并同步 iCloud。")
            }
            .onAppear {
                store.refreshAuthStatus()
            }
        }
    }

    // MARK: - Hero Summary & Action Card

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    BadgePill(
                        text: "iCloud 图库 · \(store.authStatus.title)",
                        color: store.authStatus.canReadPhotos ? CleanerTheme.brandEmerald : CleanerTheme.brandAmber,
                        icon: store.authStatus.canReadPhotos ? "icloud.fill" : "lock.fill"
                    )

                    if store.hasScanned {
                        Text(ByteFormat.string(from: store.totalReclaimableBytes))
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(CleanerTheme.brandAccent)
                            .monospacedDigit()
                            .padding(.top, 2)
                        Text("已扫 \(store.totalScannedCount) 张 · \(store.similarGroups.count) 组相似 · AI 已析 \(store.analyzedGroupCount) 组")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("AI 智能照片清理")
                            .font(.title3.weight(.bold))
                            .padding(.top, 4)
                        Text("Apple Vision 本机极速聚类 + 自定义视觉大模型挑出最佳表情")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()

                Button {
                    store.showAISettings = true
                } label: {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(store.activeAIProfile?.name ?? "配置模型")
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                        Text(store.scanOptions.analysisResolutionPreset.shortTitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            // Scan Filter Pickers
            HStack(spacing: 10) {
                Menu {
                    Picker("相似度", selection: $store.scanOptions.similarityPreset) {
                        ForEach(PhotoSimilarityPreset.allCases) { preset in
                            Text(preset.rawValue).tag(preset)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "square.stack.3d.up")
                        Text("相似度：\(store.scanOptions.similarityPreset.shortTitle)")
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                    }
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color(.secondarySystemFill), in: Capsule())
                }
                .disabled(store.isScanning)

                Menu {
                    Picker("时间窗口", selection: $store.scanOptions.timeWindow) {
                        ForEach(PhotoTimeWindowOption.allCases) { window in
                            Text(window.title).tag(window)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                        Text(store.scanOptions.timeWindow.title)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                    }
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color(.secondarySystemFill), in: Capsule())
                }
                .disabled(store.isScanning)

                Spacer()

                Button {
                    showIgnoredSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "eye.slash")
                        Text(store.ignoredGroups.isEmpty ? "已忽略" : "已忽略 (\(store.ignoredGroups.count))")
                    }
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color(.secondarySystemFill), in: Capsule())
                }
                .buttonStyle(.plain)
            }

            // Primary Action Buttons
            HStack(spacing: 10) {
                Button {
                    Task { await store.scanPhotos() }
                } label: {
                    Label(store.hasScanned ? "重新扫描" : "开始扫描", systemImage: "magnifyingglass")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(.white)
                        .background(CleanerTheme.heroGradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .disabled(store.isScanning || store.isAnalyzingWithAI)

                if !store.similarGroups.isEmpty {
                    Button {
                        Task { await store.analyzeAllGroupsWithAI() }
                    } label: {
                        Label("AI 一键挑最佳", systemImage: "sparkles")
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
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Floating HUD Toast & Progress

    private func floatingToast(
        message: String,
        isError: Bool,
        showSettingsButton: Bool,
        onDismiss: @escaping () -> Void
    ) -> some View {
        let tint = isError ? CleanerTheme.brandCoral : CleanerTheme.brandBlue
        return HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.2))
                    .frame(width: 24, height: 24)
                Image(systemName: isError ? "exclamationmark.triangle.fill" : "info.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
            }
            Text(message)
                .font(.caption.weight(.medium))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if showSettingsButton {
                Button("去设置") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .font(.caption.weight(.semibold))
            }
            Text("\(toastRemainingSeconds)s")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.regularMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(tint.opacity(0.08))
                )
        }
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(tint.opacity(0.42), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
        .task(id: "\(isError)-\(message)") {
            toastRemainingSeconds = 5
            for remaining in stride(from: 4, through: 0, by: -1) {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                if remaining == 0 {
                    withAnimation(.snappy) {
                        onDismiss()
                    }
                } else {
                    toastRemainingSeconds = remaining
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
                    .tint(CleanerTheme.brandAccent)
            }
            HStack {
                Spacer()
                Button(store.isAnalyzingWithAI ? "暂停（已自动缓存）" : "停止扫描") {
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
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Empty States

    private var emptyScanPrompt: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.stack.fill")
                .font(.system(size: 42))
                .foregroundStyle(CleanerTheme.heroGradient)
            Text("发现连拍与相似照片")
                .font(.headline)
            Text("先由本机 Apple Vision 极速分组（支持 iCloud 图库按需加载缩略图，不占磁盘下原图），再由自定义视觉大模型精细挑出表情最自然的一张。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var noSimilarFoundCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 40))
                .foregroundStyle(CleanerTheme.brandEmerald)
            Text("未发现相似照片组")
                .font(.headline)
            Text("已扫描 \(store.totalScannedCount) 张照片。可尝试将「相似度」调为「宽松」后重新扫描。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Similar Groups List

    private var groupListSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("相似照片组（\(displayedGroups.count)）")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    filterUnanalyzedOnly.toggle()
                } label: {
                    Label("仅看未分析", systemImage: filterUnanalyzedOnly ? "checkmark.circle.fill" : "circle")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(filterUnanalyzedOnly ? CleanerTheme.brandAccent : .secondary)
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

    // MARK: - Floating Bottom Delete Bar

    private var floatingDeleteBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("已勾选 \(store.selectedForDeletion.count) 张待清理")
                    .font(.subheadline.weight(.semibold))
                Text("可释放 \(ByteFormat.string(from: store.selectedDeletionBytes)) · 移入最近删除")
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
                    Text("移至最近删除")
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
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.16), radius: 14, y: 4)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}

private struct GroupListRowCard: View {
    let group: SimilarPhotoGroup
    let selectedDeleteCount: Int
    let loader: PhotoImageLoader

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    var body: some View {
        HStack(spacing: 12) {
            if let first = group.photos.first {
                AsyncPhotoThumbnail(photo: first, maxDimension: 180, loader: loader)
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("\(group.photos.count) 张相似")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    if group.isAILowConfidence {
                        BadgePill(text: "需人工确认", color: CleanerTheme.brandAmber)
                    } else if group.aiResult != nil {
                        BadgePill(text: "AI 已选", color: CleanerTheme.brandEmerald)
                    } else if group.aiError != nil {
                        BadgePill(text: "失败", color: CleanerTheme.brandCoral)
                    }
                }

                Text(Self.dateFormatter.string(from: group.captureDate))
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                HStack(spacing: 6) {
                    Text("可省 \(ByteFormat.string(from: group.reclaimableBytes))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(CleanerTheme.brandAccent)
                    if selectedDeleteCount > 0 {
                        Text("· 已勾 \(selectedDeleteCount) 张")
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
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(group.isAILowConfidence ? CleanerTheme.brandAmber.opacity(0.45) : Color.clear, lineWidth: 1)
        )
    }
}

private struct IgnoredPhotoGroupsSheet: View {
    @Bindable var store: PhotoCleanerStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if store.ignoredGroups.isEmpty {
                    ContentUnavailableView(
                        "暂无已忽略的照片组",
                        systemImage: "eye.slash",
                        description: Text("点击「不再提示」或在相似组中删除部分并保留多张照片后，记录会显示在这里。")
                    )
                } else {
                    List {
                        ForEach(store.ignoredGroups) { record in
                            HStack(spacing: 12) {
                                Image(systemName: "checkmark.shield.fill")
                                    .foregroundStyle(CleanerTheme.brandEmerald)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(record.displayTitle)
                                        .font(.subheadline.weight(.medium))
                                    Text("包含 \(record.photoIDs.count) 张照片 · 添加于 \(record.createdAt.formatted(date: .abbreviated, time: .shortened))")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("恢复") {
                                    withAnimation(.snappy) {
                                        store.restoreIgnoredGroup(id: record.id)
                                    }
                                }
                                .font(.caption.weight(.semibold))
                                .buttonStyle(.bordered)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .navigationTitle("已忽略照片组 (\(store.ignoredGroups.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !store.ignoredGroups.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("全部恢复", role: .destructive) {
                            withAnimation(.snappy) {
                                store.clearAllIgnoredGroups()
                            }
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
