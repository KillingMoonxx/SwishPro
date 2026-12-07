import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation

enum VideoFitUpscaler {
    enum FitError: LocalizedError {
        case noVideoTrack
        case exportSessionUnavailable
        case exportFailed(String)
        case alreadyFits
        case cancelled

        var errorDescription: String? {
            switch self {
            case .noVideoTrack:
                return "No video track found."
            case .exportSessionUnavailable:
                return "Could not start video export."
            case .exportFailed(let message):
                return message
            case .alreadyFits:
                return "Video already matches the display resolution."
            case .cancelled:
                return "Export cancelled."
            }
        }
    }

    struct FitResult {
        let outputURL: URL
        let outputSize: CGSize
        let sourceSize: CGSize
    }

    static func orientedPixelSize(of url: URL) async throws -> CGSize {
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw FitError.noVideoTrack
        }
        let natural = try await track.load(.naturalSize)
        let transform = try await track.load(.preferredTransform)
        let rect = CGRect(origin: .zero, size: natural).applying(transform)
        return CGSize(width: abs(rect.width), height: abs(rect.height))
    }

    /// Returns true when the video must be scaled up to cover the display in pixels.
    static func needsUpscale(sourceURL: URL, targetPixelSize: CGSize) async throws -> Bool {
        let source = try await orientedPixelSize(of: sourceURL)
        guard source.width > 1, source.height > 1 else { return true }
        let coverScale = max(
            targetPixelSize.width / source.width,
            targetPixelSize.height / source.height
        )
        return coverScale > 1.05
    }

    /// Upscales (Lanczos) and center-crops the video to exactly cover `targetPixelSize`.
    static func fitToDisplay(
        sourceURL: URL,
        targetPixelSize: CGSize,
        destinationURL: URL,
        progressHandler: (@Sendable (Double) -> Void)? = nil
    ) async throws -> FitResult {
        let target = evenSize(targetPixelSize)
        let sourceSize = try await orientedPixelSize(of: sourceURL)

        guard sourceSize.width > 1, sourceSize.height > 1 else {
            throw FitError.noVideoTrack
        }

        let coverScale = max(target.width / sourceSize.width, target.height / sourceSize.height)
        if coverScale <= 1.05 {
            throw FitError.alreadyFits
        }

        let asset = AVURLAsset(url: sourceURL)
        let frameDuration = try await preferredFrameDuration(for: asset)

        let composition = AVMutableVideoComposition(asset: asset) { request in
            let input = request.sourceImage.clampedToExtent()
            let extent = input.extent
            guard extent.width > 1, extent.height > 1 else {
                request.finish(with: input, context: nil)
                return
            }

            let scale = max(target.width / extent.width, target.height / extent.height)
            let lanczos = CIFilter.lanczosScaleTransform()
            lanczos.inputImage = input
            lanczos.scale = Float(scale)
            lanczos.aspectRatio = 1

            guard let scaled = lanczos.outputImage else {
                request.finish(with: input, context: nil)
                return
            }

            let scaledExtent = scaled.extent
            let originX = scaledExtent.midX - target.width / 2
            let originY = scaledExtent.midY - target.height / 2
            let crop = CGRect(x: originX, y: originY, width: target.width, height: target.height)
            let cropped = scaled
                .cropped(to: crop)
                .transformed(by: CGAffineTransform(translationX: -crop.origin.x, y: -crop.origin.y))

            request.finish(with: cropped, context: nil)
        }
        composition.renderSize = target
        composition.frameDuration = frameDuration
        if #available(macOS 13.0, *) {
            composition.renderScale = 1.0
        }

        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }

        guard let export = AVAssetExportSession(
            asset: asset,
            presetName: AVAssetExportPresetHighestQuality
        ) else {
            throw FitError.exportSessionUnavailable
        }

        export.videoComposition = composition
        export.outputURL = destinationURL
        export.outputFileType = .mp4
        export.shouldOptimizeForNetworkUse = false

        let progressTask = Task { @MainActor in
            while !Task.isCancelled {
                progressHandler?(Double(export.progress))
                try? await Task.sleep(nanoseconds: 120_000_000)
            }
        }

        defer { progressTask.cancel() }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            export.exportAsynchronously {
                switch export.status {
                case .completed:
                    continuation.resume()
                case .cancelled:
                    continuation.resume(throwing: FitError.cancelled)
                default:
                    let message = export.error?.localizedDescription ?? "Unknown export error"
                    continuation.resume(throwing: FitError.exportFailed(message))
                }
            }
        }

        progressHandler?(1)
        return FitResult(outputURL: destinationURL, outputSize: target, sourceSize: sourceSize)
    }

    private static func preferredFrameDuration(for asset: AVAsset) async throws -> CMTime {
        if let track = try await asset.loadTracks(withMediaType: .video).first {
            let rates = try await track.load(.nominalFrameRate)
            if rates > 1 {
                return CMTime(value: 1, timescale: CMTimeScale(max(1, Int32(rates.rounded()))))
            }
            let minDuration = try await track.load(.minFrameDuration)
            if minDuration.isValid && !minDuration.isIndefinite && minDuration.seconds > 0 {
                return minDuration
            }
        }
        return CMTime(value: 1, timescale: 30)
    }

    private static func evenSize(_ size: CGSize) -> CGSize {
        CGSize(
            width: max(2, (size.width / 2).rounded(.toNearestOrAwayFromZero) * 2),
            height: max(2, (size.height / 2).rounded(.toNearestOrAwayFromZero) * 2)
        )
    }
}
