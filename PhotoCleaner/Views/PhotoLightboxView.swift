import AVFoundation
import AVKit
import SwiftUI

struct PhotoLightboxView: View {
    let photos: [PhotoItem]
    let group: SimilarPhotoGroup?
    let initialPhotoID: String
    @Bindable var store: PhotoCleanerStore

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cleanerAppearance) private var appearance
    @State private var currentIndex: Int
    @State private var player: AVPlayer?

    init(group: SimilarPhotoGroup, initialPhotoID: String, store: PhotoCleanerStore) {
        self.photos = group.photos
        self.group = group
        self.initialPhotoID = initialPhotoID
        self.store = store
        let idx = group.photos.firstIndex(where: { $0.id == initialPhotoID }) ?? 0
        self._currentIndex = State(initialValue: idx)
    }

    init(photos: [PhotoItem], initialPhotoID: String, store: PhotoCleanerStore) {
        self.photos = photos
        self.group = nil
        self.initialPhotoID = initialPhotoID
        self.store = store
        let idx = photos.firstIndex(where: { $0.id == initialPhotoID }) ?? 0
        self._currentIndex = State(initialValue: idx)
    }

    private var currentPhoto: PhotoItem? {
        guard photos.indices.contains(currentIndex) else { return photos.first }
        return photos[currentIndex]
    }

    private var canGoPrev: Bool { currentIndex > 0 }
    private var canGoNext: Bool { currentIndex < photos.count - 1 }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top Header Bar
                HStack(spacing: 10) {
                    if let photo = currentPhoto {
                        if photos.count > 1 {
                            Text("\(currentIndex + 1) / \(photos.count)")
                                .font(.caption.weight(.bold).monospacedDigit())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(appearance.resolvedAccent.opacity(0.24), in: Capsule())
                                .foregroundStyle(.white)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(photo.filename)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                if photo.isLivePhoto {
                                    mediaTag("LIVE", color: CleanerTheme.brandAmber)
                                }
                                if photo.isRAW {
                                    mediaTag("RAW", color: CleanerTheme.brandCyan)
                                }
                                if photo.isHDR {
                                    mediaTag("HDR", color: CleanerTheme.brandEmerald)
                                }
                                if let dur = photo.durationText {
                                    mediaTag(dur, color: CleanerTheme.brandRose)
                                }
                            }
                            Text("\(photo.resolutionText) · \(ByteFormat.string(from: photo.fileSize))")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.75))
                        }
                    }
                    Spacer()
                    Button {
                        player?.pause()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .keyboardShortcut(.escape, modifiers: [])
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.black.opacity(0.75))

                // Main Media Stage (Image Carousel or Native VideoPlayer)
                ZStack {
                    if let photo = currentPhoto, photo.isVideo {
                        if let player {
                            VideoPlayer(player: player)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            ProgressView(L10n.t("正在加载视频…", "Loading video…"))
                                .tint(.white)
                                .foregroundStyle(.white)
                        }
                    } else {
                        TabView(selection: $currentIndex) {
                            ForEach(Array(photos.enumerated()), id: \.element.id) { idx, photo in
                                ZoomablePhotoPage(photo: photo, loader: store.engine.imageLoader)
                                    .tag(idx)
                            }
                        }
                        .tabViewStyle(.page(indexDisplayMode: .never))
                    }

                    // Floating Left / Right navigation arrows (supports hardware keyboard ←/→ on iPad)
                    if photos.count > 1 {
                        HStack {
                            Button {
                                step(-1)
                            } label: {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 36, height: 36)
                                    .background(.ultraThinMaterial, in: Circle())
                                    .overlay(Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 0.9))
                            }
                            .buttonStyle(.plain)
                            .keyboardShortcut(.leftArrow, modifiers: [])
                            .disabled(!canGoPrev)
                            .opacity(canGoPrev ? 0.88 : 0.22)
                            .padding(.leading, 10)

                            Spacer()

                            Button {
                                step(1)
                            } label: {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 36, height: 36)
                                    .background(.ultraThinMaterial, in: Circle())
                                    .overlay(Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 0.9))
                            }
                            .buttonStyle(.plain)
                            .keyboardShortcut(.rightArrow, modifiers: [])
                            .disabled(!canGoNext)
                            .opacity(canGoNext ? 0.88 : 0.22)
                            .padding(.trailing, 10)
                        }
                        .allowsHitTesting(true)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Clickable Bottom Filmstrip for quick jumping
                if photos.count > 1 && photos.count <= 30 {
                    ScrollViewReader { proxy in
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(Array(photos.enumerated()), id: \.element.id) { idx, item in
                                    let isCurrent = idx == currentIndex
                                    let isMarked = store.selectedForDeletion.contains(item.id)
                                    Button {
                                        withAnimation(.easeOut(duration: 0.16)) {
                                            currentIndex = idx
                                        }
                                    } label: {
                                        AsyncPhotoThumbnail(photo: item, maxDimension: 140, loader: store.engine.imageLoader)
                                            .frame(width: 54, height: 54)
                                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                    .strokeBorder(
                                                        isCurrent
                                                            ? appearance.resolvedAccent
                                                            : (isMarked ? CleanerTheme.brandCoral.opacity(0.8) : Color.white.opacity(0.18)),
                                                        lineWidth: isCurrent ? 2.4 : 1.2
                                                    )
                                            )
                                            .overlay(alignment: .topTrailing) {
                                                if isMarked {
                                                    Image(systemName: "trash.circle.fill")
                                                        .font(.caption2)
                                                        .foregroundStyle(CleanerTheme.brandCoral)
                                                        .background(Color.black.opacity(0.6), in: Circle())
                                                        .padding(2)
                                                }
                                            }
                                            .opacity(isCurrent ? 1.0 : 0.72)
                                    }
                                    .buttonStyle(.plain)
                                    .id(idx)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                        }
                        .onChange(of: currentIndex) { _, newIdx in
                            withAnimation(.easeOut(duration: 0.2)) {
                                proxy.scrollTo(newIdx, anchor: .center)
                            }
                        }
                    }
                    .background(Color.black.opacity(0.82))
                }

                // Bottom Action Bar
                if let photo = currentPhoto {
                    let isMarked = store.selectedForDeletion.contains(photo.id)
                    HStack(spacing: 10) {
                        Button {
                            store.toggleDeletion(for: photo.id)
                        } label: {
                            Label(
                                isMarked ? L10n.t("改为保留", "Keep") : L10n.t("标记待清理", "Mark Delete"),
                                systemImage: isMarked ? "checkmark.circle.fill" : "trash.fill"
                            )
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .foregroundStyle(.white)
                            .background(
                                (isMarked ? CleanerTheme.brandEmerald : CleanerTheme.brandCoral).opacity(0.92),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                        }

                        if let group {
                            Button {
                                store.keepOnlyPhoto(photo.id, in: group)
                                dismiss()
                            } label: {
                                Text(L10n.t("本组仅留此张", "Keep Only This"))
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .foregroundStyle(.white)
                                    .background(appearance.heroGradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                        } else {
                            Button {
                                player?.pause()
                                store.ignorePhotoPermanently(photo)
                                dismiss()
                            } label: {
                                Label(L10n.t("不再提示", "Ignore"), systemImage: "checkmark.shield")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .foregroundStyle(.white)
                                    .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                    .background(Color.black.opacity(0.85))
                }
            }
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
        .task(id: currentPhoto?.id) {
            player?.pause()
            player = nil
            guard let photo = currentPhoto, photo.isVideo else { return }
            if let playerItem = await store.engine.imageLoader.loadAVPlayerItem(for: photo) {
                if !Task.isCancelled {
                    let avPlayer = AVPlayer(playerItem: playerItem)
                    player = avPlayer
                    avPlayer.play()
                }
            }
        }
    }

    private func step(_ delta: Int) {
        let next = max(0, min(photos.count - 1, currentIndex + delta))
        if next != currentIndex {
            withAnimation(.easeOut(duration: 0.16)) {
                currentIndex = next
            }
        }
    }

    private func mediaTag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(color.opacity(0.85), in: Capsule())
    }
}

/// Full-screen pinch-zoom preview for ignored photo IDs from the Ignored subpage.
struct IgnoredPhotoPreviewView: View {
    let photoID: String
    let loader: PhotoImageLoader

    @Environment(\.dismiss) private var dismiss
    @State private var uiImage: UIImage?
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let uiImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .gesture(
                        MagnifyGesture()
                            .onChanged { value in
                                scale = max(1.0, min(5.0, lastScale * value.magnification))
                            }
                            .onEnded { _ in
                                lastScale = scale
                            }
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(.snappy) {
                            if scale > 1.2 {
                                scale = 1.0
                                lastScale = 1.0
                            } else {
                                scale = 2.5
                                lastScale = 2.5
                            }
                        }
                    }
            } else {
                ProgressView(L10n.t("正在加载高清预览图…", "Loading high-res preview…"))
                    .tint(.white)
                    .foregroundStyle(.white)
            }

            VStack {
                HStack {
                    Text(L10n.t("已忽略照片预览", "Ignored Photo Preview"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                Spacer()
            }
        }
        .task(id: photoID) {
            uiImage = await loader.loadUIImage(forPhotoID: photoID, maxPixelDimension: 1800, allowNetwork: true)
        }
    }
}

private struct ZoomablePhotoPage: View {
    let photo: PhotoItem
    let loader: PhotoImageLoader

    @State private var uiImage: UIImage?
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0

    var body: some View {
        ZStack {
            if let uiImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .gesture(
                        MagnifyGesture()
                            .onChanged { value in
                                scale = max(1.0, min(5.0, lastScale * value.magnification))
                            }
                            .onEnded { _ in
                                lastScale = scale
                            }
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(.snappy) {
                            if scale > 1.2 {
                                scale = 1.0
                                lastScale = 1.0
                            } else {
                                scale = 2.5
                                lastScale = 2.5
                            }
                        }
                    }
            } else {
                ProgressView(L10n.t("正在加载高清原图…", "Loading high-res preview…"))
                    .tint(.white)
                    .foregroundStyle(.white)
            }
        }
        .task(id: photo.id) {
            let dim = photo.isCloudAsset ? 1800 : 0
            uiImage = await loader.loadUIImage(for: photo, maxPixelDimension: dim, allowNetwork: true)
        }
    }
}
