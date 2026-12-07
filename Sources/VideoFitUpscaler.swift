import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import CoreVideo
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

    static func needsUpscale(sourceURL: URL, targetPixelSize: CGSize) async throws -> Bool {
        let source = try await orientedPixelSize(of: sourceURL)
        return coverScale(source: source, target: targetPixelSize) > 1.05
    }

    /// Upscales with Lanczos, keeping the source aspect ratio.
    /// Uses AVAssetReader/Writer frame-by-frame (avoids AVVideoComposition CI smear bugs).
    static func fitToDisplay(
        sourceURL: URL,
        targetPixelSize: CGSize,
        destinationURL: URL,
        progressHandler: (@Sendable (Double) -> Void)? = nil
    ) async throws -> FitResult {
        let sourceSize = try await orientedPixelSize(of: sourceURL)
        guard sourceSize.width > 1, sourceSize.height > 1 else {
            throw FitError.noVideoTrack
        }

        let scaleFactor = coverScale(source: sourceSize, target: targetPixelSize)
        if scaleFactor <= 1.05 {
            throw FitError.alreadyFits
        }

        let outputSize = evenSize(
            CGSize(
                width: sourceSize.width * scaleFactor,
                height: sourceSize.height * scaleFactor
            )
        )

        try await exportFrameByFrame(
            sourceURL: sourceURL,
            outputSize: outputSize,
            destinationURL: destinationURL,
            progressHandler: progressHandler
        )

        return FitResult(outputURL: destinationURL, outputSize: outputSize, sourceSize: sourceSize)
    }

    private static func exportFrameByFrame(
        sourceURL: URL,
        outputSize: CGSize,
        destinationURL: URL,
        progressHandler: (@Sendable (Double) -> Void)?
    ) async throws {
        let asset = AVURLAsset(url: sourceURL)
        guard let videoTrack = try await asset.loadTracks(withMediaType: .video).first else {
            throw FitError.noVideoTrack
        }

        let duration = try await asset.load(.duration)
        let preferredTransform = try await videoTrack.load(.preferredTransform)
        let nominalRate = try await videoTrack.load(.nominalFrameRate)

        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }

        let reader = try AVAssetReader(asset: asset)
        let readerOutput = AVAssetReaderTrackOutput(
            track: videoTrack,
            outputSettings: [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)
            ]
        )
        readerOutput.alwaysCopiesSampleData = false
        guard reader.canAdd(readerOutput) else { throw FitError.exportSessionUnavailable }
        reader.add(readerOutput)

        let writer = try AVAssetWriter(outputURL: destinationURL, fileType: .mp4)
        let outW = Int(outputSize.width)
        let outH = Int(outputSize.height)
        let bitrate = max(12_000_000, outW * outH * 6)

        let writerInput = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: outW,
                AVVideoHeightKey: outH,
                AVVideoCompressionPropertiesKey: [
                    AVVideoAverageBitRateKey: bitrate,
                    AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                    AVVideoExpectedSourceFrameRateKey: max(1, Int(nominalRate.rounded())),
                ] as [String: Any],
            ]
        )
        writerInput.expectsMediaDataInRealTime = false
        writerInput.transform = .identity

        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: writerInput,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
                kCVPixelBufferWidthKey as String: outW,
                kCVPixelBufferHeightKey as String: outH,
                kCVPixelBufferMetalCompatibilityKey as String: true,
            ]
        )

        guard writer.canAdd(writerInput) else { throw FitError.exportSessionUnavailable }
        writer.add(writerInput)

        guard reader.startReading() else {
            throw FitError.exportFailed(reader.error?.localizedDescription ?? "Reader failed to start")
        }
        guard writer.startWriting() else {
            throw FitError.exportFailed(writer.error?.localizedDescription ?? "Writer failed to start")
        }
        writer.startSession(atSourceTime: .zero)

        let ciContext = CIContext(options: [
            .cacheIntermediates: false,
            .useSoftwareRenderer: false,
        ])
        let canvasRect = CGRect(origin: .zero, size: outputSize)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let queue = DispatchQueue(label: "com.swishpro.fit.export")

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            final class ResumeOnce: @unchecked Sendable {
                private let lock = NSLock()
                private var resumed = false
                let continuation: CheckedContinuation<Void, Error>

                init(_ continuation: CheckedContinuation<Void, Error>) {
                    self.continuation = continuation
                }

                func finish(_ result: Result<Void, Error>) {
                    lock.lock()
                    defer { lock.unlock() }
                    guard !resumed else { return }
                    resumed = true
                    switch result {
                    case .success:
                        continuation.resume()
                    case .failure(let error):
                        continuation.resume(throwing: error)
                    }
                }
            }

            let gate = ResumeOnce(continuation)

            writerInput.requestMediaDataWhenReady(on: queue) {
                while writerInput.isReadyForMoreMediaData {
                    if reader.status == .failed {
                        writerInput.markAsFinished()
                        writer.cancelWriting()
                        gate.finish(.failure(
                            FitError.exportFailed(reader.error?.localizedDescription ?? "Read failed")
                        ))
                        return
                    }

                    guard let sample = readerOutput.copyNextSampleBuffer() else {
                        writerInput.markAsFinished()
                        writer.finishWriting {
                            if writer.status == .completed {
                                progressHandler?(1)
                                gate.finish(.success(()))
                            } else {
                                gate.finish(.failure(
                                    FitError.exportFailed(writer.error?.localizedDescription ?? "Write failed")
                                ))
                            }
                        }
                        return
                    }

                    let pts = CMSampleBufferGetPresentationTimeStamp(sample)
                    guard let pixelBuffer = CMSampleBufferGetImageBuffer(sample) else { continue }

                    guard let rendered = renderFrame(
                        pixelBuffer: pixelBuffer,
                        preferredTransform: preferredTransform,
                        outputSize: outputSize,
                        canvasRect: canvasRect,
                        ciContext: ciContext,
                        colorSpace: colorSpace,
                        pixelBufferPool: adaptor.pixelBufferPool
                    ) else {
                        continue
                    }

                    if !adaptor.append(rendered, withPresentationTime: pts) {
                        writerInput.markAsFinished()
                        writer.cancelWriting()
                        gate.finish(.failure(
                            FitError.exportFailed(writer.error?.localizedDescription ?? "Append failed")
                        ))
                        return
                    }

                    if duration.seconds > 0 {
                        progressHandler?(min(0.99, pts.seconds / duration.seconds))
                    }
                }
            }
        }
    }

    private static func renderFrame(
        pixelBuffer: CVPixelBuffer,
        preferredTransform: CGAffineTransform,
        outputSize: CGSize,
        canvasRect: CGRect,
        ciContext: CIContext,
        colorSpace: CGColorSpace,
        pixelBufferPool: CVPixelBufferPool?
    ) -> CVPixelBuffer? {
        var image = CIImage(cvPixelBuffer: pixelBuffer)

        // Bake orientation into pixels so the writer uses identity transform.
        if preferredTransform != .identity {
            image = image.transformed(by: preferredTransform)
        }
        let orientedExtent = image.extent
        if orientedExtent.origin != .zero {
            image = image.transformed(
                by: CGAffineTransform(
                    translationX: -orientedExtent.origin.x,
                    y: -orientedExtent.origin.y
                )
            )
        }

        let src = image.extent
        guard src.width > 1, src.height > 1 else { return nil }

        // Uniform scale only — preserve aspect ratio exactly.
        let scale = min(outputSize.width / src.width, outputSize.height / src.height)
        let lanczos = CIFilter.lanczosScaleTransform()
        lanczos.inputImage = image
        lanczos.scale = Float(scale)
        lanczos.aspectRatio = 1
        guard let scaled = lanczos.outputImage else { return nil }

        let scaledExtent = scaled.extent
        let translate = CGAffineTransform(
            translationX: (outputSize.width - scaledExtent.width) * 0.5 - scaledExtent.origin.x,
            y: (outputSize.height - scaledExtent.height) * 0.5 - scaledExtent.origin.y
        )
        let placed = scaled.transformed(by: translate)
        let black = CIImage(color: CIColor(red: 0, green: 0, blue: 0, alpha: 1)).cropped(to: canvasRect)
        let finalImage = placed.composited(over: black).cropped(to: canvasRect)

        var output: CVPixelBuffer?
        if let pool = pixelBufferPool {
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &output)
        }
        if output == nil {
            output = makePixelBuffer(width: Int(outputSize.width), height: Int(outputSize.height))
        }
        guard let outBuffer = output else { return nil }

        ciContext.render(
            finalImage,
            to: outBuffer,
            bounds: canvasRect,
            colorSpace: colorSpace
        )
        return outBuffer
    }

    private static func makePixelBuffer(width: Int, height: Int) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        let attrs: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true,
            kCVPixelBufferMetalCompatibilityKey: true,
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            attrs as CFDictionary,
            &buffer
        )
        return status == kCVReturnSuccess ? buffer : nil
    }

    private static func coverScale(source: CGSize, target: CGSize) -> CGFloat {
        guard source.width > 1, source.height > 1 else { return 1 }
        return max(target.width / source.width, target.height / source.height)
    }

    private static func evenSize(_ size: CGSize) -> CGSize {
        CGSize(
            width: max(2, (size.width / 2).rounded(.toNearestOrAwayFromZero) * 2),
            height: max(2, (size.height / 2).rounded(.toNearestOrAwayFromZero) * 2)
        )
    }
}
