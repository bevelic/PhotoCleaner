import Foundation
import Photos

public enum PhotoSourceError: LocalizedError, Sendable {
    case photoLibraryAccessDenied
    case deletionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .photoLibraryAccessDenied:
            return L10n.t(
                "未获得系统照片图库访问权限。请在「设置 → 隐私与安全性 → 照片」中允许 PhotoCleaner 访问。",
                "Photo Library access is denied. Please allow PhotoCleaner in Settings → Privacy & Security → Photos."
            )
        case .deletionFailed(let detail):
            return L10n.t("删除照片失败：\(detail)", "Failed to delete photos: \(detail)")
        }
    }
}

public final class PhotoSourceService: @unchecked Sendable {
    public static let rawImageExtensions: Set<String> = [
        "dng", "cr2", "cr3", "nef", "arw", "raf", "orf", "rw2", "pef", "srw"
    ]

    public init() {}

    // MARK: - PhotoKit Authorization

    public func photoLibraryAuthorizationStatus() -> PhotoLibraryAuthStatus {
        Self.mapAuthStatus(PHPhotoLibrary.authorizationStatus(for: .readWrite))
    }

    public func requestPhotoLibraryAuthorization() async -> PhotoLibraryAuthStatus {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return Self.mapAuthStatus(status)
    }

    private static func mapAuthStatus(_ status: PHAuthorizationStatus) -> PhotoLibraryAuthStatus {
        switch status {
        case .notDetermined: return .notDetermined
        case .authorized: return .authorized
        case .limited: return .limited
        case .denied: return .denied
        case .restricted: return .restricted
        @unknown default: return .denied
        }
    }

    // MARK: - Fetch Photo Albums

    public func fetchPhotoAlbums() async -> [PhotoAlbumOption] {
        let status = photoLibraryAuthorizationStatus()
        guard status.canReadPhotos else { return [] }

        return await Task.detached(priority: .userInitiated) {
            var albums: [PhotoAlbumOption] = []
            let countOptions = PHFetchOptions()
            countOptions.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)

            // User-created albums (exclude read-only iCloud Shared Albums & Photo Stream which PhotoKit cannot delete from)
            let userAlbums = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: nil)
            userAlbums.enumerateObjects { collection, _, _ in
                guard collection.assetCollectionSubtype != .albumCloudShared,
                      collection.assetCollectionSubtype != .albumMyPhotoStream else {
                    return
                }
                guard let title = collection.localizedTitle, !title.isEmpty else { return }
                let assets = PHAsset.fetchAssets(in: collection, options: countOptions)
                if assets.count > 0 {
                    albums.append(PhotoAlbumOption(
                        id: collection.localIdentifier,
                        title: title,
                        assetCount: assets.count
                    ))
                }
            }

            // Key smart albums (Favorites, Screenshots, Selfies)
            let smartSubtypes: [PHAssetCollectionSubtype] = [.smartAlbumFavorites, .smartAlbumScreenshots, .smartAlbumSelfPortraits]
            for subtype in smartSubtypes {
                let smart = PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: subtype, options: nil)
                smart.enumerateObjects { collection, _, _ in
                    guard let title = collection.localizedTitle, !title.isEmpty else { return }
                    let assets = PHAsset.fetchAssets(in: collection, options: countOptions)
                    if assets.count > 0 {
                        albums.append(PhotoAlbumOption(
                            id: collection.localIdentifier,
                            title: title,
                            assetCount: assets.count
                        ))
                    }
                }
            }

            return albums.sorted { $0.assetCount > $1.assetCount }
        }.value
    }

    // MARK: - Fetch Photo Library (including iCloud Photos)

    public func fetchPhotoLibraryItems(
        albumIdentifier: String? = nil,
        dateRange: PhotoDateRangeFilter = .all,
        includeLargeVideos: Bool = true,
        largeVideoMinBytes: Int64 = 50 * 1024 * 1024,
        isCancelled: @escaping @Sendable () -> Bool = { false },
        onProgress: (@Sendable (PhotoScanProgress) -> Void)? = nil
    ) async throws -> [PhotoItem] {
        var status = photoLibraryAuthorizationStatus()
        if status == .notDetermined {
            status = await requestPhotoLibraryAuthorization()
        }
        guard status.canReadPhotos else {
            throw PhotoSourceError.photoLibraryAccessDenied
        }

        let cutoffDate = dateRange.cutoffDate()

        return await Task.detached(priority: .userInitiated) {
            let fetchOptions = PHFetchOptions()
            fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
            fetchOptions.includeHiddenAssets = false

            var predicates: [NSPredicate] = []
            if includeLargeVideos {
                predicates.append(NSPredicate(
                    format: "mediaType == %d OR mediaType == %d",
                    PHAssetMediaType.image.rawValue,
                    PHAssetMediaType.video.rawValue
                ))
            } else {
                predicates.append(NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue))
            }
            if let cutoffDate {
                predicates.append(NSPredicate(format: "creationDate >= %@", cutoffDate as NSDate))
            }
            fetchOptions.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)

            let result: PHFetchResult<PHAsset>
            if let albumID = albumIdentifier,
               let collection = PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [albumID], options: nil).firstObject {
                result = PHAsset.fetchAssets(in: collection, options: fetchOptions)
            } else {
                result = PHAsset.fetchAssets(with: fetchOptions)
            }

            let total = result.count
            var items: [PhotoItem] = []
            items.reserveCapacity(total)

            onProgress?(PhotoScanProgress(
                phase: .loadingLibrary,
                processedCount: 0,
                totalCount: total,
                detail: L10n.t("发现 \(total) 个媒体项目，正在读取元数据…", "Found \(total) media items, reading metadata…")
            ))

            for index in 0..<total {
                if isCancelled() { break }
                let asset = result.object(at: index)
                let isVideo = asset.mediaType == .video
                let resources = PHAssetResource.assetResources(for: asset)
                let primaryResource: PHAssetResource?
                if isVideo {
                    primaryResource = resources.first(where: { $0.type == .video || $0.type == .fullSizeVideo }) ?? resources.first
                } else {
                    primaryResource = resources.first(where: { $0.type == .photo || $0.type == .fullSizePhoto }) ?? resources.first
                }

                let filename = primaryResource?.originalFilename ?? (isVideo ? "VID_\(index + 1).MOV" : "IMG_\(index + 1).JPG")
                let fileSize: Int64
                if let exactSize = primaryResource?.value(forKey: "fileSize") as? Int64, exactSize > 0 {
                    fileSize = exactSize
                } else if isVideo {
                    fileSize = max(5_000_000, Int64(asset.duration * 1_800_000))
                } else {
                    fileSize = max(250_000, Int64(asset.pixelWidth) * Int64(asset.pixelHeight) / 3)
                }

                if isVideo && fileSize < largeVideoMinBytes {
                    continue
                }

                let isLocallyAvailable = (primaryResource?.value(forKey: "locallyAvailable") as? Bool) ?? true
                let subtypes = asset.mediaSubtypes
                let ext = (filename as NSString).pathExtension.lowercased()
                let isRAW = !isVideo && (
                    Self.rawImageExtensions.contains(ext)
                    || resources.contains(where: { $0.type == .alternatePhoto })
                )

                items.append(PhotoItem(
                    id: "ph://\(asset.localIdentifier)",
                    localIdentifier: asset.localIdentifier,
                    filename: filename,
                    creationDate: asset.creationDate ?? asset.modificationDate ?? Date.distantPast,
                    pixelWidth: asset.pixelWidth,
                    pixelHeight: asset.pixelHeight,
                    fileSize: fileSize,
                    isFavorite: asset.isFavorite,
                    isCloudAsset: !isLocallyAvailable,
                    isLivePhoto: !isVideo && subtypes.contains(.photoLive),
                    isRAW: isRAW,
                    isHDR: !isVideo && subtypes.contains(.photoHDR),
                    isScreenshot: !isVideo && subtypes.contains(.photoScreenshot),
                    isVideo: isVideo,
                    durationSeconds: isVideo ? asset.duration : nil
                ))

                if (index + 1) % 250 == 0 || index + 1 == total {
                    onProgress?(PhotoScanProgress(
                        phase: .loadingLibrary,
                        processedCount: index + 1,
                        totalCount: total,
                        detail: L10n.t("已读取 \(index + 1) / \(total) 个项目元数据", "Read metadata for \(index + 1) / \(total) items")
                    ))
                }
            }

            return items
        }.value
    }

    // MARK: - Delete from Apple Photos (Moves to Recently Deleted / 30 days)

    public func deletePhotoLibraryAssets(localIdentifiers: [String]) async throws -> [String] {
        guard !localIdentifiers.isEmpty else { return [] }
        let status = photoLibraryAuthorizationStatus()
        guard status.canReadPhotos else {
            throw PhotoSourceError.photoLibraryAccessDenied
        }

        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: localIdentifiers, options: nil)
        guard fetchResult.count > 0 else { return [] }

        var foundIDs: [String] = []
        fetchResult.enumerateObjects { asset, _, _ in
            foundIDs.append(asset.localIdentifier)
        }
        let idsToRemove = foundIDs

        do {
            try await PHPhotoLibrary.shared().performChanges {
                let assets = PHAsset.fetchAssets(withLocalIdentifiers: idsToRemove, options: nil)
                PHAssetChangeRequest.deleteAssets(assets)
            }
            return idsToRemove
        } catch {
            throw PhotoSourceError.deletionFailed(error.localizedDescription)
        }
    }
}
