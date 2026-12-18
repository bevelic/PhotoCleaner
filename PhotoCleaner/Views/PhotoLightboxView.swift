import SwiftUI

struct PhotoLightboxView: View {
    let group: SimilarPhotoGroup
    let initialPhotoID: String
    @Bindable var store: PhotoCleanerStore

    @Environment(\.dismiss) private var dismiss
    @State private var currentPhotoID: String

    init(group: SimilarPhotoGroup, initialPhotoID: String, store: PhotoCleanerStore) {
        self.group = group
        self.initialPhotoID = initialPhotoID
        self.store = store
        self._currentPhotoID = State(initialValue: initialPhotoID)
    }

    private var currentPhoto: PhotoItem? {
        group.photos.first { $0.id == currentPhotoID } ?? group.photos.first
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            TabView(selection: $currentPhotoID) {
                ForEach(group.photos) { photo in
                    ZoomablePhotoPage(photo: photo, loader: store.engine.imageLoader)
                        .tag(photo.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .automatic))

            VStack {
                // Top bar
                HStack {
                    if let photo = currentPhoto,
                       let idx = group.photos.firstIndex(where: { $0.id == photo.id }) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("#\(idx + 1) · \(photo.filename)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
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
                    HStack(spacing: 12) {
                        Button {
                            store.toggleDeletion(for: photo.id)
                        } label: {
                            Label(isMarked ? "改为保留" : "标记待清理", systemImage: isMarked ? "checkmark.circle.fill" : "trash.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .foregroundStyle(.white)
                                .background(
                                    (isMarked ? CleanerTheme.brandEmerald : CleanerTheme.brandCoral).opacity(0.9),
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                )
                        }

                        Button {
                            store.keepOnlyPhoto(photo.id, in: group)
                            dismiss()
                        } label: {
                            Text("本组仅留此张")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .foregroundStyle(.white)
                                .background(CleanerTheme.heroGradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
            }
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
                ProgressView("正在加载高清原图…")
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
