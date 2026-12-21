import SwiftUI

/// Multi-photo comparison sheet supporting 2-photo split view or 3–4 photo 2×2 grid,
/// with BOTH global synchronized zoom and per-photo independent zoom, pan & double-tap 2.5×.
struct PhotoCompareView: View {
    let group: SimilarPhotoGroup
    @Bindable var store: PhotoCleanerStore

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cleanerAppearance) private var appearance

    @State private var slotIndices: [Int]
    @State private var globalZoomScale: CGFloat = 1.0
    @State private var individualZooms: [Int: CGFloat] = [:]
    @State private var individualBaseZooms: [Int: CGFloat] = [:]
    @State private var individualPans: [Int: CGSize] = [:]
    @State private var individualBasePans: [Int: CGSize] = [:]

    init(group: SimilarPhotoGroup, initialPhotoIDs: [String] = [], store: PhotoCleanerStore) {
        self.group = group
        self.store = store

        var resolved: [Int] = initialPhotoIDs.compactMap { id in
            group.photos.firstIndex(where: { $0.id == id })
        }
        if resolved.count < 2 {
            var defaults: [Int] = []
            if let bestID = group.recommendedBestID,
               let bestIdx = group.photos.firstIndex(where: { $0.id == bestID }) {
                defaults.append(bestIdx)
            }
            for idx in group.photos.indices where !defaults.contains(idx) {
                defaults.append(idx)
                if defaults.count == 2 { break }
            }
            resolved = defaults
        }
        if resolved.count > 4 {
            resolved = Array(resolved.prefix(4))
        }
        self._slotIndices = State(initialValue: resolved)
    }

    private var isMultiGrid: Bool {
        slotIndices.count >= 3
    }

    private var hasAnyZoomOrPan: Bool {
        globalZoomScale > 1.01
            || individualZooms.values.contains(where: { $0 > 1.01 })
            || individualPans.values.contains(where: { $0 != .zero })
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                topControlBar

                GeometryReader { geo in
                    let isLandscape = geo.size.width > geo.size.height
                    Group {
                        if isMultiGrid {
                            VStack(spacing: 6) {
                                HStack(spacing: 6) {
                                    compareCell(slot: 0)
                                    compareCell(slot: 1)
                                }
                                HStack(spacing: 6) {
                                    compareCell(slot: 2)
                                    if slotIndices.count > 3 {
                                        compareCell(slot: 3)
                                    } else {
                                        ZStack {
                                            Color(white: 0.08)
                                            VStack(spacing: 6) {
                                                Image(systemName: "square.grid.2x2")
                                                    .font(.title3)
                                                    .foregroundStyle(.white.opacity(0.35))
                                                Text(L10n.t("已选 3 张对比", "3 Photos Selected"))
                                                    .font(.caption)
                                                    .foregroundStyle(.white.opacity(0.5))
                                            }
                                        }
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    }
                                }
                            }
                        } else if isLandscape {
                            HStack(spacing: 6) {
                                ForEach(0..<slotIndices.count, id: \.self) { slot in
                                    compareCell(slot: slot)
                                }
                            }
                        } else {
                            VStack(spacing: 6) {
                                ForEach(0..<slotIndices.count, id: \.self) { slot in
                                    compareCell(slot: slot)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                }

                bottomGlobalZoomBar
            }
        }
    }

    // MARK: - Top Control Bar

    private var topControlBar: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Label(
                    isMultiGrid
                        ? L10n.t("田字格多图对比（\(slotIndices.count) 张）", "2×2 Compare (\(slotIndices.count))")
                        : L10n.t("双图同步缩放对比", "Side-by-Side Compare"),
                    systemImage: isMultiGrid ? "square.grid.2x2.fill" : "rectangle.split.2x1.fill"
                )
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                Text(L10n.t("底部滑动可全局同步缩放，单图支持独立缩放/双击 2.5× 拖动", "Global slider + per-photo pinch, pan & double-tap 2.5×"))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.66))
                    .lineLimit(1)
            }

            Spacer()

            if hasAnyZoomOrPan {
                Button {
                    resetAllTransforms()
                } label: {
                    Text(L10n.t("全部重置", "Reset"))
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

    // MARK: - Compare Cell

    @ViewBuilder
    private func compareCell(slot: Int) -> some View {
        let photoIdx = slotIndices.indices.contains(slot) ? slotIndices[slot] : 0
        let photo: PhotoItem? = group.photos.indices.contains(photoIdx) ? group.photos[photoIdx] : nil
        let localZoom = individualZooms[slot] ?? 1.0
        let effectiveZoom = max(1.0, min(6.0, globalZoomScale * localZoom))

        if let photo {
            let isMarked = store.selectedForDeletion.contains(photo.id)
            let isAIBest = group.aiResult?.bestPhotoID == photo.id
            let eval = group.aiResult?.evaluations[photo.id]

            VStack(spacing: 0) {
                // Cell Header: Photo Switcher + Per-Photo Zoom Controls
                HStack(spacing: 5) {
                    Menu {
                        ForEach(Array(group.photos.enumerated()), id: \.offset) { idx, candidate in
                            let bestTag = group.recommendedBestID == candidate.id ? " ★" : ""
                            Button {
                                slotIndices[slot] = idx
                                resetSlotTransform(slot)
                            } label: {
                                Label(
                                    "#\(idx + 1) \(candidate.filename)\(bestTag)",
                                    systemImage: idx == photoIdx ? "circle.inset.filled" : "circle"
                                )
                            }
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Text("#\(photoIdx + 1)")
                                .font(.caption2.weight(.bold).monospacedDigit())
                            if isAIBest {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 9))
                                    .foregroundStyle(CleanerTheme.brandEmerald)
                            }
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 8, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.15), in: Capsule())
                    }

                    if let score = eval?.score {
                        Text("\(Int(score.rounded()))分")
                            .font(.system(size: 10, weight: .bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 2.5)
                            .background(score >= 80 ? CleanerTheme.brandEmerald : CleanerTheme.brandAmber, in: Capsule())
                    }

                    Spacer(minLength: 2)

                    // Independent per-cell zoom controls (- / scale / +)
                    HStack(spacing: 2) {
                        Button {
                            withAnimation(.snappy) {
                                let next = max(1.0, localZoom - 0.5)
                                individualZooms[slot] = next
                                individualBaseZooms[slot] = next
                                if next <= 1.01 && globalZoomScale <= 1.01 {
                                    individualPans[slot] = .zero
                                    individualBasePans[slot] = .zero
                                }
                            }
                        } label: {
                            Image(systemName: "minus")
                                .font(.system(size: 9, weight: .bold))
                                .frame(width: 20, height: 20)
                                .foregroundStyle(.white.opacity(localZoom <= 1.01 ? 0.35 : 0.9))
                        }
                        .buttonStyle(.plain)
                        .disabled(localZoom <= 1.01)

                        Text(String(format: "%.1f×", effectiveZoom))
                            .font(.system(size: 10, weight: .semibold).monospacedDigit())
                            .foregroundStyle(localZoom > 1.01 ? appearance.resolvedAccent : .white.opacity(0.8))
                            .frame(minWidth: 28)
                            .onTapGesture {
                                resetSlotTransform(slot)
                            }

                        Button {
                            withAnimation(.snappy) {
                                let next = min(5.0, localZoom + 0.5)
                                individualZooms[slot] = next
                                individualBaseZooms[slot] = next
                            }
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 9, weight: .bold))
                                .frame(width: 20, height: 20)
                                .foregroundStyle(.white.opacity(localZoom >= 5.0 ? 0.35 : 0.9))
                        }
                        .buttonStyle(.plain)
                        .disabled(localZoom >= 5.0)
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.12), in: Capsule())
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.08))
                .zIndex(10)

                // Independent + Synced Image Viewport (strictly clipped)
                CompareCellViewport(
                    photo: photo,
                    loader: store.engine.imageLoader,
                    globalZoomScale: globalZoomScale,
                    localZoom: Binding(
                        get: { individualZooms[slot] ?? 1.0 },
                        set: { individualZooms[slot] = $0 }
                    ),
                    baseLocalZoom: Binding(
                        get: { individualBaseZooms[slot] ?? 1.0 },
                        set: { individualBaseZooms[slot] = $0 }
                    ),
                    panOffset: Binding(
                        get: { individualPans[slot] ?? .zero },
                        set: { individualPans[slot] = $0 }
                    ),
                    basePanOffset: Binding(
                        get: { individualBasePans[slot] ?? .zero },
                        set: { individualBasePans[slot] = $0 }
                    )
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .contentShape(Rectangle())

                // Cell Action Footer
                HStack(spacing: 6) {
                    Button {
                        withAnimation(.snappy) {
                            store.toggleDeletion(for: photo.id)
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: isMarked ? "trash.fill" : "checkmark.circle.fill")
                                .font(.system(size: 10))
                            Text(isMarked ? L10n.t("待清理", "Delete") : L10n.t("保留", "Keep"))
                                .font(.caption2.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            (isMarked ? CleanerTheme.brandCoral : CleanerTheme.brandEmerald).opacity(0.9),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 2)

                    if !isMultiGrid {
                        Text(ByteFormat.string(from: photo.fileSize))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.65))
                    }

                    Button {
                        withAnimation(.snappy) {
                            store.keepOnlyPhoto(photo.id, in: group)
                        }
                    } label: {
                        Text(L10n.t("仅留此张", "Keep Only"))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(appearance.heroGradient, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.08))
                .zIndex(10)
            }
            .background(Color(white: 0.08))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        isMarked
                            ? CleanerTheme.brandCoral.opacity(0.75)
                            : (isAIBest ? CleanerTheme.brandEmerald.opacity(0.75) : Color.white.opacity(0.14)),
                        lineWidth: 1.5
                    )
            )
        }
    }

    // MARK: - Bottom Global Synced Zoom Slider

    private var bottomGlobalZoomBar: some View {
        HStack(spacing: 10) {
            Text(L10n.t("同步缩放", "Sync"))
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.78))

            Slider(
                value: Binding(
                    get: { Double(globalZoomScale) },
                    set: { newVal in
                        let clamped = CGFloat(newVal)
                        globalZoomScale = clamped
                        if clamped <= 1.01 {
                            for slot in slotIndices.indices where (individualZooms[slot] ?? 1.0) <= 1.01 {
                                individualPans[slot] = .zero
                                individualBasePans[slot] = .zero
                            }
                        }
                    }
                ),
                in: 1.0...5.0,
                step: 0.25
            )
            .tint(appearance.resolvedAccent)

            Text(String(format: "%.1f×", globalZoomScale))
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
                .frame(width: 36, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.88))
        .zIndex(20)
    }

    private func resetSlotTransform(_ slot: Int) {
        withAnimation(.snappy) {
            individualZooms[slot] = 1.0
            individualBaseZooms[slot] = 1.0
            individualPans[slot] = .zero
            individualBasePans[slot] = .zero
        }
    }

    private func resetAllTransforms() {
        withAnimation(.snappy) {
            globalZoomScale = 1.0
            individualZooms = [:]
            individualBaseZooms = [:]
            individualPans = [:]
            individualBasePans = [:]
        }
    }
}

private struct CompareCellViewport: View {
    let photo: PhotoItem
    let loader: PhotoImageLoader
    let globalZoomScale: CGFloat
    @Binding var localZoom: CGFloat
    @Binding var baseLocalZoom: CGFloat
    @Binding var panOffset: CGSize
    @Binding var basePanOffset: CGSize

    @State private var uiImage: UIImage?
    @State private var isLoading = false

    private var effectiveZoom: CGFloat {
        max(1.0, min(6.0, globalZoomScale * localZoom))
    }

    var body: some View {
        ZStack {
            Color.black

            if let uiImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(effectiveZoom)
                    .offset(panOffset)
                    .gesture(
                        MagnifyGesture()
                            .onChanged { value in
                                let next = max(1.0, min(5.0, baseLocalZoom * value.magnification))
                                localZoom = next
                                if next <= 1.01 && globalZoomScale <= 1.01 {
                                    panOffset = .zero
                                    basePanOffset = .zero
                                }
                            }
                            .onEnded { _ in
                                baseLocalZoom = localZoom
                            }
                    )
                    .simultaneousGesture(
                        DragGesture()
                            .onChanged { value in
                                guard effectiveZoom > 1.01 else { return }
                                panOffset = CGSize(
                                    width: basePanOffset.width + value.translation.width,
                                    height: basePanOffset.height + value.translation.height
                                )
                            }
                            .onEnded { _ in
                                basePanOffset = panOffset
                            }
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(.snappy) {
                            if localZoom > 1.05 {
                                localZoom = 1.0
                                baseLocalZoom = 1.0
                                panOffset = .zero
                                basePanOffset = .zero
                            } else {
                                localZoom = 2.5
                                baseLocalZoom = 2.5
                            }
                        }
                    }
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
            var loaded = await loader.loadUIImage(for: photo, maxPixelDimension: dim, allowNetwork: true)
            if loaded == nil {
                loaded = await loader.loadUIImage(for: photo, maxPixelDimension: 900, allowNetwork: true)
            }
            if !Task.isCancelled {
                uiImage = loaded
                isLoading = false
            }
        }
    }
}
