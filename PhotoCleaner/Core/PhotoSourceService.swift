import Foundation
import Photos

public enum PhotoSourceError: LocalizedError, Sendable {
    case photoLibraryAccessDenied
    case deletionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .photoLibraryAccessDenied:
            return "未获得系统照片图库访问权限。请在「设置 → 隐私与安全性 → 照片」中允许 PhotoCleaner 访问。"
        case .deletionFailed(let detail):
            return "删除照片失败：\(detail)"
        }
    }
}

public final class PhotoSourceService: @unchecked Sendable {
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

    // MARK: - Fetch Photo Library (including iCloud Photos)

    public func fetchPhotoLibraryItems(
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

        return await Task.detached(priority: .userInitiated) {
            let fetchOptions = PHFetchOptions()
            fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
            fetchOptions.includeHiddenAssets = false

            let result = PHAsset.fetchAssets(with: .image, options: fetchOptions)
            let total = result.count
            var items: [PhotoItem] = []
            items.reserveCapacity(total)

            onProgress?(PhotoScanProgress(
                phase: .loadingLibrary,
                processedCount: 0,
                totalCount: total,
                detail: "发现 \(total) 张照片，正在读取元数据…"
            ))

            for index in 0..<total {
                if isCancelled() { break }
                let asset = result.object(at: index)
                let resources = PHAssetResource.assetResources(for: asset)
                let primaryResource = resources.first(where: { $0.type == .photo || $0.type == .fullSizePhoto }) ?? resources.first

                let filename = primaryResource?.originalFilename ?? "IMG_\(index + 1).JPG"
                let fileSize: Int64
                if let exactSize = primaryResource?.value(forKey: "fileSize") as? Int64, exactSize > 0 {
                    fileSize = exactSize
                } else {
                    fileSize = max(250_000, Int64(asset.pixelWidth) * Int64(asset.pixelHeight) / 3)
                }

                let isLocallyAvailable = (primaryResource?.value(forKey: "locallyAvailable") as? Bool) ?? true
                items.append(PhotoItem(
                    id: "ph://\(asset.localIdentifier)",
                    localIdentifier: asset.localIdentifier,
                    filename: filename,
                    creationDate: asset.creationDate ?? asset.modificationDate ?? Date.distantPast,
                    pixelWidth: asset.pixelWidth,
                    pixelHeight: asset.pixelHeight,
                    fileSize: fileSize,
                    isFavorite: asset.isFavorite,
                    isCloudAsset: !isLocallyAvailable
                ))

                if (index + 1) % 250 == 0 || index + 1 == total {
                    onProgress?(PhotoScanProgress(
                        phase: .loadingLibrary,
                        processedCount: index + 1,
                        totalCount: total,
                        detail: "已读取 \(index + 1) / \(total) 张照片信息"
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
