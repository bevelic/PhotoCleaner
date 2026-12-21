import SwiftUI

struct PhotoCompareView: View {
    let group: SimilarPhotoGroup
    @Bindable var store: PhotoCleanerStore

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cleanerAppearance) private var appearance

    @State private var leftPhotoID: String
    @State private var rightPhotoID: String
    @State private var zoomScale: CGFloat = 1.0
    @State private var baseZoomScale: CGFloat = 1.0
    @State private var panOffset: CGSize = .zero
    @State private var basePanOffset: CGSize = .zero

    init(group: SimilarPhotoGroup, store: PhotoCleanerStore) {
        self.group = group
        self.store = store
        let first = group.recommendedBestID ?? group.photos.first?.id ?? ""
        let second = group.photos.first(where: { $0.id != first })?.id ?? first
        self._leftPhotoID = State(initialValue: first)
        self._rightPhotoID = State(initialValue: second)
    }

    private var leftPhoto: PhotoItem? {
        group.photos.first { $0.id == leftPhotoID } ?? group.photos.first
    }

    private var rightPhoto: PhotoItem? {
        group.photos.first { $0.id == rightPhotoID } ?? group.photos.dropFirst().first ?? group.photos.first
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                topControlBar

                GeometryReader { geo in
                    let isLandscape = geo.size.width > geo.size.height
                    Group {
                        if isLandscape {
                            HStack(spacing: 6) {
                                comparePane(
                                    photo: leftPhoto,
                                    selection: $leftPhotoID,
                                    paneLabel: "A"
                                )
                                comparePane(
                                    photo: rightPhoto,
                                    selection: $rightPhotoID,
                                    paneLabel: "B"
                                )
                            }
                        } else {
                            VStack(spacing: 6) {
                                comparePane(
                                    photo: leftPhoto,
                                    selection: $leftPhotoID,
                                    paneLabel: "A"
                                )
                                comparePane(
                                    photo: rightPhoto,
                                    selection: $rightPhotoID,
                                    paneLabel: "B"
                                )
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                }

                bottomZoomBar
            }
        }
    }

    // MARK: - Top Control Bar

    private var topControlBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.t("双图同步对比", "Side-by-Side Compare"))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Text(L10n.t("双指缩放或拖动可同步查看两张照片细节", "Pinch or drag to zoom and pan both photos in sync"))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.68))
            }

            Spacer()

            if zoomScale > 1.01 {
                Button {
                    resetTransform()
                } label: {
                    Text(L10n.t("重置 1×", "Reset 1×"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.16), in: Capsule())
                }
                .buttonStyle(.plain)
            }

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.88))
        .zIndex(20)
    }

    // MARK: - Compare Pane

    @ViewBuilder
    private func comparePane(
        photo: PhotoItem?,
        selection: Binding<String>,
        paneLabel: String
    ) -> some View {
        if let photo {
            let isMarked = store.selectedForDeletion.contains(photo.id)
            let isAIBest = group.aiResult?.bestPhotoID == photo.id
            let eval = group.aiResult?.evaluations[photo.id]

            VStack(spacing: 0) {
                // Pane header with photo switcher & badges
                HStack(spacing: 6) {
                    Menu {
                        ForEach(Array(group.photos.enumerated()), id: \.element.id) { idx, candidate in
                            Button {
                                selection.wrappedValue = candidate.id
                            } label: {
                                HStack {
                                    Text("#\(idx + 1) · \(candidate.filename)")
                                    if candidate.id == photo.id {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            let idx = (group.photos.firstIndex(where: { $0.id == photo.id }) ?? 0) + 1
                            Text("\(paneLabel) · #\(idx)")
                                .font(.caption.weight(.bold).monospacedDigit())
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.15), in: Capsule())
                    }

                    if isAIBest {
                        BadgePill(text: L10n.t("AI 最佳", "AI Best"), color: CleanerTheme.brandEmerald, icon: "sparkles")
                    }
                    if let score = eval?.score {
                        Text("\(Int(score.rounded()))分")
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(score >= 80 ? CleanerTheme.brandEmerald : CleanerTheme.brandAmber, in: Capsule())
                    } else if let sharp = photo.sharpnessScore {
                        Text(String(format: "%.0f", sharp))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.75))
                    }

                    Spacer(minLength: 4)

                    Text("\(photo.resolutionText) · \(ByteFormat.string(from: photo.fileSize))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.08))
                .zIndex(10)

                // Synchronized zoom & pan image viewport (strictly clipped so hit testing never leaks out)
                ComparePhotoViewport(
                    photo: photo,
                    loader: store.engine.imageLoader,
                    zoomScale: $zoomScale,
                    baseZoomScale: $baseZoomScale,
                    panOffset: $panOffset,
                    basePanOffset: $basePanOffset,
                    onDoubleTap: toggleDoubleTapZoom
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .contentShape(Rectangle())

                // Pane quick action footer
                HStack(spacing: 8) {
                    Button {
                        withAnimation(.snappy) {
                            store.toggleDeletion(for: photo.id)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: isMarked ? "trash.fill" : "checkmark.circle.fill")
                            Text(isMarked ? L10n.t("待清理", "Delete") : L10n.t("保留", "Keep"))
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            (isMarked ? CleanerTheme.brandCoral : CleanerTheme.brandEmerald).opacity(0.9),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button {
                        withAnimation(.snappy) {
                            store.keepOnlyPhoto(photo.id, in: group)
                        }
                    } label: {
                        Text(L10n.t("仅留此张", "Keep Only"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(appearance.heroGradient, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.08))
                .zIndex(10)
            }
            .background(Color(white: 0.08))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        isMarked ? CleanerTheme.brandCoral.opacity(0.7) : (isAIBest ? CleanerTheme.brandEmerald.opacity(0.75) : Color.white.opacity(0.14)),
                        lineWidth: 1.5
                    )
            )
        }
    }

    // MARK: - Bottom Synchronized Zoom Slider

    private var bottomZoomBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "minus.magnifyingglass")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))

            Slider(
                value: Binding(
                    get: { Double(zoomScale) },
                    set: { newVal in
                        let clamped = CGFloat(newVal)
                        zoomScale = clamped
                        baseZoomScale = clamped
                        if clamped <= 1.01 {
                            panOffset = .zero
                            basePanOffset = .zero
                        }
                    }
                ),
                in: 1.0...4.0
            )
            .tint(appearance.resolvedAccent)

            Image(systemName: "plus.magnifyingglass")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))

            Text(String(format: "%.1f×", zoomScale))
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
                .frame(width: 38, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.88))
        .zIndex(20)
    }

    private func toggleDoubleTapZoom() {
        withAnimation(.snappy) {
            if zoomScale > 1.2 {
                resetTransform()
            } else {
                zoomScale = 2.5
                baseZoomScale = 2.5
            }
        }
    }

    private func resetTransform() {
        withAnimation(.snappy) {
            zoomScale = 1.0
            baseZoomScale = 1.0
            panOffset = .zero
            basePanOffset = .zero
        }
    }
}

private struct ComparePhotoViewport: View {
    let photo: PhotoItem
    let loader: PhotoImageLoader
    @Binding var zoomScale: CGFloat
    @Binding var baseZoomScale: CGFloat
    @Binding var panOffset: CGSize
    @Binding var basePanOffset: CGSize
    let onDoubleTap: () -> Void

    @State private var uiImage: UIImage?
    @State private var isLoading = false

    var body: some View {
        ZStack {
            Color.black

            if let uiImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(zoomScale)
                    .offset(panOffset)
                    .gesture(
                        MagnifyGesture()
                            .onChanged { value in
                                let next = max(1.0, min(4.0, baseZoomScale * value.magnification))
                                zoomScale = next
                                if next <= 1.01 {
                                    panOffset = .zero
                                    basePanOffset = .zero
                                }
                            }
                            .onEnded { _ in
                                baseZoomScale = zoomScale
                            }
                    )
                    .simultaneousGesture(
                        DragGesture()
                            .onChanged { value in
                                guard zoomScale > 1.01 else { return }
                                panOffset = CGSize(
                                    width: basePanOffset.width + value.translation.width,
                                    height: basePanOffset.height + value.translation.height
                                )
                            }
                            .onEnded { _ in
                                basePanOffset = panOffset
                            }
                    )
                    .onTapGesture(count: 2, perform: onDoubleTap)
            } else if isLoading {
                ProgressView()
                    .tint(.white)
            } else {
                Image(systemName: "photo")
                    .font(.title2)
                    .foregroundStyle(.white.opacity(0.4))
            }
        }
        .task(id: photo.id) {
            isLoading = true
            uiImage = nil
            let dim = photo.isCloudAsset ? 1600 : 2048
            let loaded = await loader.loadUIImage(for: photo, maxPixelDimension: dim, allowNetwork: true)
            if !Task.isCancelled {
                uiImage = loaded
                isLoading = false
            }
        }
    }
}
