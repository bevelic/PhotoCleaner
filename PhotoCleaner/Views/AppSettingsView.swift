import SwiftUI

struct AppSettingsView: View {
    @Bindable var store: PhotoCleanerStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cleanerAppearance) private var appearance

    private enum SettingsTab: String, CaseIterable, Identifiable {
        case appearance
        case general
        case permissions
        case history

        var id: String { rawValue }

        var title: String {
            switch self {
            case .appearance: return L10n.t("外观主题", "Theme")
            case .general: return L10n.t("通用设置", "General")
            case .permissions: return L10n.t("权限体检", "Privacy")
            case .history: return L10n.t("清理历史", "History")
            }
        }
    }

    @State private var selectedTab: SettingsTab = .appearance

    var body: some View {
        NavigationStack {
            ZStack {
                CleanerCanvasBackground()

                VStack(spacing: 12) {
                    Picker("", selection: $selectedTab) {
                        ForEach(SettingsTab.allCases) { tab in
                            Text(tab.title).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.top, 6)

                    ScrollView {
                        VStack(spacing: 16) {
                            switch selectedTab {
                            case .appearance:
                                appearanceSection
                            case .general:
                                generalSection
                            case .permissions:
                                permissionsSection
                            case .history:
                                historySection
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 28)
                    }
                }
            }
            .navigationTitle(L10n.t("设置", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.t("完成", "Done")) {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                store.refreshAuthStatus()
            }
        }
    }

    // MARK: - 1. Appearance & 4 Themes

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.t("主题预设", "Theme Presets"))
                    .font(.headline)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(AppThemePreset.allCases) { preset in
                        let isSelected = store.theme == preset
                        Button {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                store.setTheme(preset)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                // Mini live theme preview swatch
                                ZStack(alignment: .topTrailing) {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(preset.canvasBaseColor)
                                        .frame(height: 54)
                                        .overlay {
                                            HStack(spacing: 6) {
                                                ForEach(Array(preset.previewColors.enumerated()), id: \.offset) { _, color in
                                                    Circle()
                                                        .fill(color)
                                                        .frame(width: 18, height: 18)
                                                        .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8))
                                                }
                                            }
                                        }
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(preset.cardBorderColor, lineWidth: 1)
                                        )

                                    if isSelected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.subheadline)
                                            .foregroundStyle(appearance.resolvedAccent)
                                            .padding(5)
                                    }
                                }

                                Text(preset.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)

                                Text(preset.subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .cleanerCard(cornerRadius: 14, isHighlighted: isSelected)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(14)
            .cleanerCard(cornerRadius: 18)

            // Accent Color
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.t("界面强调色", "Accent Color"))
                    .font(.headline)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                    ForEach(AppAccentChoice.allCases) { choice in
                        let isSelected = store.accentChoice == choice
                        Button {
                            withAnimation(.snappy) {
                                store.setAccentChoice(choice)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(choice.color)
                                    .frame(width: 14, height: 14)
                                Text(choice.title)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(isSelected ? choice.color.opacity(0.18) : Color.primary.opacity(0.05))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(isSelected ? choice.color : Color.clear, lineWidth: 1.5)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(14)
            .cleanerCard(cornerRadius: 18)

            // Liquid Glass Toggle
            VStack(alignment: .leading, spacing: 8) {
                Toggle(
                    isOn: Binding(
                        get: { store.enableLiquidGlass },
                        set: { store.setEnableLiquidGlass($0) }
                    )
                ) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.t("液态玻璃效果（Liquid Glass）", "Liquid Glass Effects"))
                            .font(.subheadline.weight(.semibold))
                        Text(L10n.t("在 iOS 26+ 启用原生液态玻璃折射材质，旧版本系统自动平滑回退为磨砂镜面高光。", "Uses native iOS 26+ Liquid Glass refraction with smooth translucent specular fallback on iOS 17–18."))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(14)
            .cleanerCard(cornerRadius: 18)
        }
    }

    // MARK: - 2. General Settings

    private var generalSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.t("语言与显示", "Language"))
                    .font(.headline)

                Picker(
                    L10n.t("界面语言", "Interface Language"),
                    selection: Binding(
                        get: { store.appLanguage },
                        set: { store.setAppLanguage($0) }
                    )
                ) {
                    ForEach(AppLanguage.allCases) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(14)
            .cleanerCard(cornerRadius: 18)

            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.t("扫描偏好", "Scan Preferences"))
                    .font(.headline)

                Toggle(
                    L10n.t("扫描大视频与录屏", "Scan Large Videos & Screen Recordings"),
                    isOn: $store.scanOptions.includeLargeVideos
                )
                .font(.subheadline)

                if store.scanOptions.includeLargeVideos {
                    HStack {
                        Text(L10n.t("大视频体积阈值", "Large Video Threshold"))
                            .font(.subheadline)
                        Spacer()
                        Picker("", selection: $store.scanOptions.largeVideoMinBytes) {
                            Text("30 MB").tag(Int64(30 * 1024 * 1024))
                            Text("50 MB").tag(Int64(50 * 1024 * 1024))
                            Text("100 MB").tag(Int64(100 * 1024 * 1024))
                            Text("200 MB").tag(Int64(200 * 1024 * 1024))
                        }
                        .pickerStyle(.menu)
                    }
                }

                Divider().opacity(0.4)

                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("AI 送审图片分辨率", "AI Analysis Image Resolution"))
                        .font(.subheadline)
                    Picker(
                        "",
                        selection: Binding(
                            get: { store.scanOptions.analysisResolutionPreset },
                            set: { store.setAnalysisResolutionPreset($0) }
                        )
                    ) {
                        ForEach(PhotoAnalysisResolutionPreset.allCases) { preset in
                            Text(preset.shortTitle).tag(preset)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text(store.scanOptions.analysisResolutionPreset.detail)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .cleanerCard(cornerRadius: 18)

            VStack(alignment: .leading, spacing: 10) {
                Text(L10n.t("视觉大模型与缓存", "Vision AI & Cache"))
                    .font(.headline)

                Button {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        store.showAISettings = true
                    }
                } label: {
                    HStack {
                        Label(
                            L10n.t("配置视觉大模型（当前：\(store.activeAIProfile?.name ?? "未配置")）", "Configure Vision Models (\(store.activeAIProfile?.name ?? "Not Set"))"),
                            systemImage: "sparkles.rectangle.stack"
                        )
                        .font(.subheadline.weight(.medium))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)

                Divider().opacity(0.4)

                Button(role: .destructive) {
                    store.clearAICache()
                } label: {
                    Label(
                        L10n.t("清空本地 AI 选片缓存（\(store.engine.cacheStore.count) 条）", "Clear AI Cache (\(store.engine.cacheStore.count) entries)"),
                        systemImage: "trash"
                    )
                    .font(.subheadline)
                }
            }
            .padding(14)
            .cleanerCard(cornerRadius: 18)
        }
    }

    // MARK: - 3. Permissions & Safety

    private var permissionsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.title3)
                        .foregroundStyle(appearance.resolvedAccent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.t("系统照片图库权限", "Photos Library Access"))
                            .font(.headline)
                        Text(L10n.t("用于读取本机与 iCloud 照片，并在确认后移入「最近删除」。", "Required to scan local & iCloud photos and move selected items to Recently Deleted."))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                HStack {
                    BadgePill(
                        text: store.authStatus.title,
                        color: store.authStatus.canReadPhotos ? CleanerTheme.brandEmerald : CleanerTheme.brandAmber,
                        icon: store.authStatus.canReadPhotos ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                    )
                    Spacer()

                    if store.authStatus == .notDetermined {
                        Button(L10n.t("请求授权", "Request")) {
                            Task { await store.requestPhotoLibraryPermission() }
                        }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.borderedProminent)
                    } else {
                        Button(L10n.t("前往系统设置", "Open Settings")) {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.bordered)
                    }
                }
            }
            .padding(14)
            .cleanerCard(cornerRadius: 18)

            VStack(alignment: .leading, spacing: 8) {
                Label(L10n.t("隐私与防误删保障", "Privacy & Safety Guarantees"), systemImage: "checkmark.shield.fill")
                    .font(.headline)
                    .foregroundStyle(CleanerTheme.brandEmerald)

                Text(L10n.t("• 所有删除操作均统一移入 Apple 照片「最近删除」，30 天内随时可恢复。\n• Apple Vision 相似度聚类与清晰度评分完全在本机 Neural Engine 离线运行。\n• API Key 仅保存于应用沙盒本地配置文件（权限 0600），不上传第三方服务器。", "• All deletions go to Apple Photos Recently Deleted (recoverable for 30 days).\n• Vision clustering and sharpness scoring run 100% locally on-device.\n• API Keys stay inside app sandbox config (0600 permissions)."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineSpacing(4)
            }
            .padding(14)
            .cleanerCard(cornerRadius: 18)
        }
    }

    // MARK: - 4. Cleanup History

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.t("累计释放空间", "Total Freed"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(ByteFormat.string(from: store.totalHistoryFreedBytes))
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(appearance.resolvedAccent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .cleanerCard(cornerRadius: 16)

                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.t("累计清理项目", "Total Cleaned"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(store.totalHistoryCleanedItems)")
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(CleanerTheme.brandEmerald)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .cleanerCard(cornerRadius: 16)
            }

            if store.cleanupHistory.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.largeTitle)
                        .foregroundStyle(.tertiary)
                    Text(L10n.t("暂无清理记录", "No Cleanup History Yet"))
                        .font(.headline)
                    Text(L10n.t("完成照片或视频清理后，释放的空间与明细会自动记录在这里。", "Freed space and cleaned items will be logged here automatically."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(28)
                .cleanerCard(cornerRadius: 18)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(L10n.t("最近清理记录（\(store.cleanupHistory.count)）", "Recent Records (\(store.cleanupHistory.count))"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(L10n.t("清空历史", "Clear"), role: .destructive) {
                            store.clearCleanupHistory()
                        }
                        .font(.caption.weight(.semibold))
                    }

                    ForEach(store.cleanupHistory) { record in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                BadgePill(text: record.category, color: appearance.resolvedAccent)
                                Text(L10n.t("清理 \(record.itemCount) 项", "\(record.itemCount) items"))
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text(ByteFormat.string(from: record.freedBytes))
                                    .font(.subheadline.weight(.bold).monospacedDigit())
                                    .foregroundStyle(CleanerTheme.brandEmerald)
                            }
                            HStack {
                                Text(record.date.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(record.modeTitle)
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            if !record.sampleItems.isEmpty {
                                Text(record.sampleItems.prefix(3).joined(separator: "、"))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            }
                        }
                        .padding(12)
                        .cleanerCard(cornerRadius: 14)
                    }
                }
            }
        }
    }
}
