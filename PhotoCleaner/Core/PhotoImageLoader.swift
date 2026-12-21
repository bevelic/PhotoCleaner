import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import Photos
import UIKit
import UniformTypeIdentifiers

public final class PhotoImageLoader: @unchecked Sendable {
    public init() {}

    // MARK: - Synchronous CGImage Loading (for background Vision feature extraction)

    /// Loads a `CGImage` synchronously from PhotoKit with a timeout guard so iCloud network stalls cannot hang scanning.
    /// Pass `maxPixelDimension <= 0` for original resolution.
    public func loadCGImageSync(
        for item: PhotoItem,
        maxPixelDimension: Int,
        allowNetwork: Bool = true,
        timeoutSeconds: TimeInterval = 8.0
    ) -> CGImage? {
        let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [item.localIdentifier], options: nil)
        guard let asset = fetch.firstObject else { return nil }

        let targetSize = maxPixelDimension <= 0
            ? PHImageManagerMaximumSize
            : CGSize(width: maxPixelDimension, height: maxPixelDimension)

        if !allowNetwork {
            let options = PHImageRequestOptions()
            options.isSynchronous = true
            options.deliveryMode = .highQualityFormat
            options.resizeMode = maxPixelDimension <= 0 ? .none : .fast
            options.isNetworkAccessAllowed = false

            var resultImage: CGImage?
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFit,
                options: options
            ) { image, _ in
                if let image {
                    resultImage = Self.orientedCGImage(from: image)
                }
            }
            return resultImage
        }

        // Async PhotoKit request wrapped with semaphore + timeout so stalled iCloud downloads auto-cancel cleanly.
        let options = PHImageRequestOptions()
        options.isSynchronous = false
        options.deliveryMode = .highQualityFormat
        options.resizeMode = maxPixelDimension <= 0 ? .none : .fast
        options.isNetworkAccessAllowed = true

        let semaphore = DispatchSemaphore(value: 0)
        let guardBox = ContinuationResumeGuard()
        let resultBox = LockedImageBox()

        let requestID = PHImageManager.default().requestImage(
            for: asset,
            targetSize: targetSize,
            contentMode: .aspectFit,
            options: options
        ) { image, info in
            let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
            let isCancelled = (info?[PHImageCancelledKey] as? Bool) ?? false
            let hasError = info?[PHImageErrorKey] != nil

            if isDegraded && !isCancelled && !hasError {
                if let image, resultBox.image == nil {
                    resultBox.image = Self.orientedCGImage(from: image)
                }
                return
            }
            if let image {
                resultBox.image = Self.orientedCGImage(from: image)
            }
            if guardBox.tryClaim() {
                semaphore.signal()
            }
        }

        let waitResult = semaphore.wait(timeout: .now() + max(1.0, timeoutSeconds))
        if waitResult == .timedOut {
            PHImageManager.default().cancelImageRequest(requestID)
        }
        return resultBox.image
    }

    // MARK: - Async Loading (for UI thumbnails, lightbox & VLM JPEG payloads)

    public func loadUIImage(
        for item: PhotoItem,
        maxPixelDimension: Int,
        allowNetwork: Bool = true
    ) async -> UIImage? {
        await loadUIImage(
            localIdentifier: item.localIdentifier,
            maxPixelDimension: maxPixelDimension,
            allowNetwork: allowNetwork
        )
    }

    /// Loads a `UIImage` from an opaque photo ID (e.g. `"ph://<localIdentifier>"`), useful for the Ignored subpage.
    public func loadUIImage(
        forPhotoID photoID: String,
        maxPixelDimension: Int,
        allowNetwork: Bool = true
    ) async -> UIImage? {
        let localID: String
        if photoID.hasPrefix("ph://") {
            localID = String(photoID.dropFirst("ph://".count))
        } else {
            localID = photoID
        }
        guard !localID.isEmpty else { return nil }
        return await loadUIImage(
            localIdentifier: localID,
            maxPixelDimension: maxPixelDimension,
            allowNetwork: allowNetwork
        )
    }

    private func loadUIImage(
        localIdentifier: String,
        maxPixelDimension: Int,
        allowNetwork: Bool
    ) async -> UIImage? {
        let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [localIdentifier], options: nil)
        guard let asset = fetch.firstObject else { return nil }

        let options = PHImageRequestOptions()
        options.isSynchronous = false
        options.deliveryMode = .highQualityFormat
        options.resizeMode = maxPixelDimension <= 0 ? .none : .fast
        options.isNetworkAccessAllowed = allowNetwork

        let targetSize = maxPixelDimension <= 0
            ? PHImageManagerMaximumSize
            : CGSize(width: maxPixelDimension, height: maxPixelDimension)

        let requestIDBox = PhotoKitRequestIDBox()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let guardBox = ContinuationResumeGuard()
                let reqID = PHImageManager.default().requestImage(
                    for: asset,
                    targetSize: targetSize,
                    contentMode: .aspectFit,
                    options: options
                ) { image, info in
                    let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                    let isCancelled = (info?[PHImageCancelledKey] as? Bool) ?? false
                    let hasError = info?[PHImageErrorKey] != nil

                    if isDegraded && !isCancelled && !hasError {
                        return
                    }
                    guard guardBox.tryClaim() else { return }
                    continuation.resume(returning: image)
                }
                requestIDBox.set(reqID)
            }
        } onCancel: {
            if let reqID = requestIDBox.get() {
                PHImageManager.default().cancelImageRequest(reqID)
            }
        }
    }

    /// Loads an `AVPlayerItem` for Apple Photos Library videos (supporting iCloud streaming).
    public func loadAVPlayerItem(for item: PhotoItem) async -> AVPlayerItem? {
        let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [item.localIdentifier], options: nil)
        guard let asset = fetch.firstObject else { return nil }

        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .automatic

        let requestIDBox = PhotoKitRequestIDBox()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<AVPlayerItem?, Never>) in
                let resumeGuard = ContinuationResumeGuard()
                let reqID = PHImageManager.default().requestPlayerItem(forVideo: asset, options: options) { playerItem, _ in
                    if resumeGuard.tryClaim() {
                        continuation.resume(returning: playerItem)
                    }
                }
                requestIDBox.set(reqID)
            }
        } onCancel: {
            if let reqID = requestIDBox.get() {
                PHImageManager.default().cancelImageRequest(reqID)
            }
        }
    }

    public func loadCGImage(
        for item: PhotoItem,
        maxPixelDimension: Int,
        allowNetwork: Bool = true
    ) async -> CGImage? {
        guard let uiImage = await loadUIImage(
            for: item,
            maxPixelDimension: maxPixelDimension,
            allowNetwork: allowNetwork
        ) else {
            return nil
        }
        return Self.orientedCGImage(from: uiImage)
    }

    public func loadJPEGData(
        for item: PhotoItem,
        maxPixelDimension: Int,
        quality: Double = 0.78,
        allowNetwork: Bool = true
    ) async -> Data? {
        guard let cgImage = await loadCGImage(
            for: item,
            maxPixelDimension: maxPixelDimension,
            allowNetwork: allowNetwork
        ) else {
            return nil
        }
        return Self.encodeJPEG(cgImage: cgImage, quality: quality)
    }

    // MARK: - Local Sharpness Estimation (Laplacian Variance + Face ROI Priority)

    public static func computeSharpnessScore(cgImage: CGImage) -> Double {
        computeSharpnessScore(cgImage: cgImage, maxAnalysisDimension: 256)
    }

    public static func computeSharpnessScore(
        cgImage: CGImage,
        normalizedROIs: [CGRect],
        maxAnalysisDimension: Int = 512
    ) -> Double {
        guard !normalizedROIs.isEmpty else {
            return computeSharpnessScore(cgImage: cgImage, maxAnalysisDimension: maxAnalysisDimension)
        }

        let imgWidth = CGFloat(cgImage.width)
        let imgHeight = CGFloat(cgImage.height)
        let imageBounds = CGRect(x: 0, y: 0, width: imgWidth, height: imgHeight)

        var weightedSum: Double = 0
        var totalWeight: Double = 0

        for roi in normalizedROIs {
            guard roi.width > 0, roi.height > 0 else { continue }
            let rawRect = CGRect(
                x: roi.minX * imgWidth,
                y: (1.0 - roi.maxY) * imgHeight,
                width: roi.width * imgWidth,
                height: roi.height * imgHeight
            )
            let paddedRect = rawRect
                .insetBy(dx: -rawRect.width * 0.1, dy: -rawRect.height * 0.1)
                .intersection(imageBounds)
                .integral

            guard paddedRect.width >= 8, paddedRect.height >= 8,
                  let faceCrop = cgImage.cropping(to: paddedRect) else {
                continue
            }

            let score = computeSharpnessScore(cgImage: faceCrop, maxAnalysisDimension: maxAnalysisDimension)
            let area = Double(paddedRect.width * paddedRect.height)
            weightedSum += score * area
            totalWeight += area
        }

        if totalWeight > 0 {
            return weightedSum / totalWeight
        }
        return computeSharpnessScore(cgImage: cgImage, maxAnalysisDimension: maxAnalysisDimension)
    }

    private static func computeSharpnessScore(cgImage: CGImage, maxAnalysisDimension: Int) -> Double {
        let maxDim = max(32, maxAnalysisDimension)
        let srcW = cgImage.width
        let srcH = cgImage.height
        guard srcW >= 4, srcH >= 4 else { return 0 }

        let scale = min(1.0, Double(maxDim) / Double(max(srcW, srcH)))
        let width = max(4, Int(Double(srcW) * scale))
        let height = max(4, Int(Double(srcH) * scale))

        var pixels = [UInt8](repeating: 0, count: width * height)
        let colorSpace = CGColorSpaceCreateDeviceGray()
        let created = pixels.withUnsafeMutableBytes { ptr -> Bool in
            guard let base = ptr.baseAddress,
                  let ctx = CGContext(
                      data: base,
                      width: width,
                      height: height,
                      bitsPerComponent: 8,
                      bytesPerRow: width,
                      space: colorSpace,
                      bitmapInfo: CGImageAlphaInfo.none.rawValue
                  ) else {
                return false
            }
            ctx.interpolationQuality = .medium
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard created else { return 0 }

        var sum: Double = 0
        var sumSq: Double = 0
        var count: Int = 0

        for y in 1..<(height - 1) {
            let row = y * width
            let rowUp = (y - 1) * width
            let rowDown = (y + 1) * width
            for x in 1..<(width - 1) {
                let center = Double(pixels[row + x])
                let lap = Double(pixels[rowUp + x])
                    + Double(pixels[rowDown + x])
                    + Double(pixels[row + x - 1])
                    + Double(pixels[row + x + 1])
                    - 4.0 * center
                sum += lap
                sumSq += lap * lap
                count += 1
            }
        }

        guard count > 0 else { return 0 }
        let mean = sum / Double(count)
        return max(0, (sumSq / Double(count)) - (mean * mean))
    }

    // MARK: - Helpers

    public static func encodeJPEG(cgImage: CGImage, quality: Double) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(
            data as CFMutableData,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: max(0.3, min(0.95, quality))
        ]
        CGImageDestinationAddImage(dest, cgImage, options as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    private static func orientedCGImage(from image: UIImage) -> CGImage? {
        if image.imageOrientation == .up, let cg = image.cgImage {
            return cg
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        guard size.width > 0, size.height > 0 else { return image.cgImage }
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let rendered = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return rendered.cgImage ?? image.cgImage
    }
}

private final class ContinuationResumeGuard: @unchecked Sendable {
    private let lock = NSLock()
    private var resumed = false

    func tryClaim() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if resumed { return false }
        resumed = true
        return true
    }
}

private final class LockedImageBox: @unchecked Sendable {
    private let lock = NSLock()
    private var _image: CGImage?

    var image: CGImage? {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _image
        }
        set {
            lock.lock()
            _image = newValue
            lock.unlock()
        }
    }
}

private final class PhotoKitRequestIDBox: @unchecked Sendable {
    private let lock = NSLock()
    private var requestID: PHImageRequestID?

    func set(_ id: PHImageRequestID) {
        lock.lock()
        requestID = id
        lock.unlock()
    }

    func get() -> PHImageRequestID? {
        lock.lock()
        defer { lock.unlock() }
        return requestID
    }
}
