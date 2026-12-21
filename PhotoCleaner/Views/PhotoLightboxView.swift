import SwiftUI

struct PhotoLightboxView: View {
    let photos: [PhotoItem]
    let group: SimilarPhotoGroup?
    let initialPhotoID: String
    @Bindable var store: PhotoCleanerStore

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cleanerAppearance) private var appearance
    @State private var currentPhotoID: String

    init(group: SimilarPhotoGroup, initialPhotoID: String, store: PhotoCleanerStore) {
        self.photos = group.photos
        self.group = group
        self.initialPhotoID = initialPhotoID
        self.store = store
        self._currentPhotoID = State(initialValue: initialPhotoID)
    }

    init(photos: [PhotoItem], initialPhotoID: String, store: PhotoCleanerStore) {
        self.photos = photos
        self.group = nil
        self.initialPhotoID = initialPhotoID
        self.store = store
        self._currentPhotoID = State(initialValue: initialPhotoID)
    }

    private var currentPhoto: PhotoItem? {
        photos.first { $0.id == currentPhotoID } ?? photos.first
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            TabView(selection: $currentPhotoID) {
                ForEach(photos) { photo in
                    ZoomablePhotoPage(photo: photo, loader: store.engine.imageLoader)
                        .tag(photo.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: photos.count > 1 ? .automatic : .never))

            VStack {
                // Top bar
                HStack {
                    if let photo = currentPhoto,
                       let idx = photos.firstIndex(where: { $0.id == photo.id }) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text("#\(idx + 1) · \(photo.filename)")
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

                // Bottom action bar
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
                    .padding(.bottom, 28)
                }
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
