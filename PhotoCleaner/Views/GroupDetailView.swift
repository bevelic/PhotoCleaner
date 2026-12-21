import SwiftUI

struct GroupDetailView: View {
    @Bindable var store: PhotoCleanerStore
    let groupID: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cleanerAppearance) private var appearance
    @State private var inspectingPhoto: PhotoItem?
    @State private var showCompareView = false

    private var group: SimilarPhotoGroup? {
        store.similarGroups.first { $0.id == groupID }
    }

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        Group {
            if let group {
                ZStack {
                    CleanerCanvasBackground()

                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            headerCard(group)

                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(Array(group.photos.enumerated()), id: \.element.id) { idx, photo in
                                    let isMarkedDelete = store.selectedForDeletion.contains(photo.id)
                                    let isAIBest = group.aiResult?.bestPhotoID == photo.id
                                    let isLocalBest = group.aiResult == nil && group.localBestPhotoID == photo.id
                                    let eval = group.aiResult?.evaluations[photo.id]

                                    PhotoGridCard(
                                        index: idx + 1,
                                        photo: photo,
                                        isMarkedForDeletion: isMarkedDelete,
                                        isAIBest: isAIBest,
                                        isLocalBest: isLocalBest,
                                        evaluation: eval,
                                        loader: store.engine.imageLoader,
                                        onToggleDeletion: {
                                            withAnimation(.snappy) {
                                                store.toggleDeletion(for: photo.id)
                                            }
                                        },
                                        onKeepOnlyThis: {
                                            withAnimation(.snappy) {
                                                store.keepOnlyPhoto(photo.id, in: group)
                                            }
                                        },
                                        onInspect: {
                                            inspectingPhoto = photo
                                        }
                                    )
                                }
                            }
                        }
                        .padding(16)
                    }
                }
                .navigationTitle(L10n.t("\(group.photos.count) 张相似照片", "\(group.photos.count) Similar Photos"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            Task { await store.analyzeSingleGroup(group, forceReanalyze: true) }
                        } label: {
                            if store.analyzingSingleGroupID == group.id {
                                ProgressView()
                            } else {
                                Label(
                                    group.aiResult == nil ? L10n.t("AI 分析", "AI Analyze") : L10n.t("重新分析", "Re-analyze"),
                                    systemImage: "sparkles"
                                )
                                .font(.subheadline.weight(.semibold))
                            }
                        }
                        .disabled(store.analyzingSingleGroupID != nil || store.isAnalyzingWithAI)
                    }
                }
                .fullScreenCover(item: $inspectingPhoto) { photo in
                    PhotoLightboxView(
                        group: group,
                        initialPhotoID: photo.id,
                        store: store
                    )
                }
                .fullScreenCover(isPresented: $showCompareView) {
                    PhotoCompareView(group: group, store: store)
                }
            } else {
                ZStack {
                    CleanerCanvasBackground()
                    ContentUnavailableView(
                        L10n.t("此分组已清理完成", "Group Cleaned"),
                        systemImage: "checkmark.circle.fill"
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func headerCard(_ group: SimilarPhotoGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                BadgePill(
                    text: L10n.t("可省 \(ByteFormat.string(from: group.reclaimableBytes))", "Save \(ByteFormat.string(from: group.reclaimableBytes))"),
                    color: appearance.resolvedAccent
                )
                Spacer()
                Text(group.captureDate.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                if group.photos.count >= 2 {
                    Button {
                        showCompareView = true
                    } label: {
                        Label(L10n.t("并排对比", "Compare"), systemImage: "rectangle.split.2x1")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(appearance.resolvedAccent.opacity(0.15), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .foregroundStyle(appearance.resolvedAccent)
                    }
                    .buttonStyle(.plain)
                }

                if let recID = group.recommendedBestID {
                    Button {
                        withAnimation(.snappy) {
                            store.keepOnlyPhoto(recID, in: group)
                        }
                    } label: {
                        Label(L10n.t("仅留最佳", "Keep Best"), systemImage: "checkmark.circle")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    withAnimation(.snappy) {
                        store.ignoreGroupPermanently(group)
                    }
                    dismiss()
                } label: {
                    Label(L10n.t("不再提示", "Ignore"), systemImage: "checkmark.shield")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            if let ai = group.aiResult {
                if ai.isLowConfidence {
                    let marginText = ai.topScoreMargin.map { String(format: "%.1f", $0) } ?? "< 5"
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(CleanerTheme.brandAmber)
                            Text(L10n.t("两张都很接近，建议人工确认", "Very close scores — review recommended"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(CleanerTheme.brandAmber)
                            Spacer()
                            BadgePill(text: L10n.t("分差 \(marginText) 分", "Diff \(marginText)"), color: CleanerTheme.brandAmber)
                        }
                        Text(ai.summaryReason)
                            .font(.subheadline)
                        Text(L10n.t("为防误删，本组未自动勾选；可点击「并排对比」同步放大细节，或直接点「仅留此张」。", "Not auto-selected to prevent accidental deletion. Use Compare to zoom side-by-side."))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(11)
                    .background(CleanerTheme.brandAmber.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                } else {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 5) {
                            Image(systemName: "sparkles")
                                .foregroundStyle(CleanerTheme.brandEmerald)
                            Text(L10n.t("AI 选片结论（\(ai.modelUsed)）", "AI Pick (\(ai.modelUsed))"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(CleanerTheme.brandEmerald)
                                .lineLimit(1)
                            Spacer()
                            if let usage = ai.tokenUsage, usage.totalTokens > 0 {
                                Text("\(usage.totalTokens) tok")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Text(ai.summaryReason)
                            .font(.subheadline)
                    }
                    .padding(11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CleanerTheme.brandEmerald.opacity(0.11), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            } else if let err = group.aiError {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(CleanerTheme.brandCoral)
                    Text(L10n.t("分析失败：\(err)", "Analysis failed: \(err)"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CleanerTheme.brandCoral.opacity(0.11), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                Text(L10n.t("当前已按本机人脸优先清晰度标出参考最佳；点击右上角「AI 分析」可让视觉大模型精细对比表情。", "Local face-priority sharpness best is highlighted. Tap AI Analyze to evaluate expressions."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .cleanerCard(cornerRadius: 16)
    }
}

private struct PhotoGridCard: View {
    let index: Int
    let photo: PhotoItem
    let isMarkedForDeletion: Bool
    let isAIBest: Bool
    let isLocalBest: Bool
    let evaluation: PhotoEvaluationItem?
    let loader: PhotoImageLoader
    let onToggleDeletion: () -> Void
    let onKeepOnlyThis: () -> Void
    let onInspect: () -> Void

    @Environment(\.cleanerAppearance) private var appearance

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            AsyncPhotoThumbnail(photo: photo, maxDimension: 520, loader: loader)
                .frame(maxWidth: .infinity)
                .frame(height: 175)
                .opacity(isMarkedForDeletion ? 0.6 : 1.0)
                .overlay(alignment: .top) {
                    HStack(spacing: 4) {
                        Text("#\(index)")
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(.ultraThinMaterial, in: Capsule())

                        if isAIBest {
                            Label(L10n.t("AI 最佳", "AI Best"), systemImage: "sparkles")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2.5)
                                .background(CleanerTheme.brandEmerald, in: Capsule())
                        } else if isLocalBest {
                            Text(L10n.t("清晰优先", "Sharpest"))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2.5)
                                .background(CleanerTheme.brandBlue, in: Capsule())
                        }

                        Spacer(minLength: 2)

                        if let score = evaluation?.score {
                            Text("\(Int(score.rounded()))分")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2.5)
                                .background(score >= 80 ? CleanerTheme.brandEmerald : (score >= 60 ? CleanerTheme.brandAmber : CleanerTheme.brandCoral), in: Capsule())
                        }
                    }
                    .padding(7)
                }
                .overlay(alignment: .bottom) {
                    HStack(spacing: 4) {
                        if photo.isCloudAsset {
                            Image(systemName: "icloud")
                                .font(.caption2)
                                .padding(5)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        if photo.isFavorite {
                            Image(systemName: "heart.fill")
                                .font(.caption2)
                                .foregroundStyle(CleanerTheme.brandCoral)
                                .padding(5)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        if photo.isLivePhoto {
                            Text("LIVE")
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2.5)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        if photo.isRAW {
                            Text("RAW")
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2.5)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        if photo.isHDR {
                            Text("HDR")
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2.5)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        Spacer()
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.caption2.weight(.semibold))
                            .padding(6)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .padding(7)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .onTapGesture(perform: onInspect)

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(ByteFormat.string(from: photo.fileSize))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(photo.resolutionText)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                if let note = evaluation?.note, !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .lineLimit(2)
                        .foregroundStyle(.primary)
                }
            }

            Divider().opacity(0.4)

            HStack {
                Button(action: onToggleDeletion) {
                    HStack(spacing: 4) {
                        Image(systemName: isMarkedForDeletion ? "trash.fill" : "checkmark.circle.fill")
                        Text(isMarkedForDeletion ? L10n.t("待清理", "Delete") : L10n.t("保留", "Keep"))
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(isMarkedForDeletion ? CleanerTheme.brandCoral : CleanerTheme.brandEmerald)
                }
                .buttonStyle(.plain)

                Spacer()

                Button(L10n.t("仅留此张", "Keep Only"), action: onKeepOnlyThis)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(appearance.resolvedAccent)
            }
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cleanerCard(
            cornerRadius: 16,
            isHighlighted: isMarkedForDeletion || isAIBest,
            highlightColor: isMarkedForDeletion ? CleanerTheme.brandCoral : CleanerTheme.brandEmerald
        )
    }
}
