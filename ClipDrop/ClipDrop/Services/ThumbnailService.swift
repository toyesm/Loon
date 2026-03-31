import AVFoundation
import CoreGraphics
import Foundation
import os

// MARK: - Thumbnail Service

enum ThumbnailService {

    // MARK: Properties

    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.clipdrop", category: "ThumbnailService")

    private static let thumbnailWidth: Int = 640
    private static let thumbnailHeight: Int = 360
    private static let jpegQuality: Double = 0.85

    /// Ordered list of FFmpeg paths to try.
    private static let ffmpegPaths: [String] = {
        var paths = [String]()
        // Bundled FFmpeg inside the app bundle
        if let bundledPath = Bundle.main.path(forAuxiliaryExecutable: "ffmpeg") {
            paths.append(bundledPath)
        }
        paths.append("/opt/homebrew/bin/ffmpeg")
        paths.append("/usr/local/bin/ffmpeg")
        return paths
    }()

    // MARK: - Public API

    /// Generates a 640x360 JPEG thumbnail for the given video file.
    /// The thumbnail is saved as `thumbnail.jpg` in the same directory as the video.
    ///
    /// Tries FFmpeg first (bundled, /opt/homebrew/bin, /usr/local/bin) for better
    /// performance, then falls back to AVAssetImageGenerator.
    ///
    /// - Parameters:
    ///   - videoURL: The URL of the source video file.
    ///   - timeSeconds: The time offset in seconds to capture the thumbnail frame.
    /// - Returns: The URL of the generated thumbnail, or `nil` on failure.
    static func generateThumbnail(for videoURL: URL, at timeSeconds: Double = 2.0) async -> URL? {
        let thumbnailURL = videoURL
            .deletingLastPathComponent()
            .appendingPathComponent("thumbnail.jpg")

        // Try FFmpeg first for better performance
        if let result = await generateWithFFmpeg(videoURL: videoURL, thumbnailURL: thumbnailURL, timeSeconds: timeSeconds) {
            return result
        }

        // Fall back to AVAssetImageGenerator
        logger.info("FFmpeg unavailable or failed; falling back to AVAssetImageGenerator")
        return await generateWithAVFoundation(videoURL: videoURL, thumbnailURL: thumbnailURL, timeSeconds: timeSeconds)
    }

    // MARK: - FFmpeg Generation

    private static func generateWithFFmpeg(videoURL: URL, thumbnailURL: URL, timeSeconds: Double) async -> URL? {
        guard let ffmpegPath = resolveFFmpegPath() else {
            logger.info("No FFmpeg binary found")
            return nil
        }

        let timeString = String(format: "%.2f", timeSeconds)
        let scaleFilter = "scale=\(thumbnailWidth):\(thumbnailHeight):force_original_aspect_ratio=decrease,pad=\(thumbnailWidth):\(thumbnailHeight):(ow-iw)/2:(oh-ih)/2"

        let process = Process()
        process.executableURL = URL(fileURLWithPath: ffmpegPath)
        process.arguments = [
            "-y",                           // Overwrite output
            "-ss", timeString,              // Seek to time
            "-i", videoURL.path,            // Input file
            "-vframes", "1",                // Single frame
            "-vf", scaleFilter,             // Scale and pad
            "-q:v", "2",                    // JPEG quality (2 ≈ 0.85)
            thumbnailURL.path               // Output file
        ]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        return await withCheckedContinuation { continuation in
            do {
                process.terminationHandler = { proc in
                    if proc.terminationStatus == 0, FileManager.default.fileExists(atPath: thumbnailURL.path) {
                        logger.info("Thumbnail generated via FFmpeg: \(thumbnailURL.path)")
                        continuation.resume(returning: thumbnailURL)
                    } else {
                        logger.warning("FFmpeg exited with status \(proc.terminationStatus)")
                        continuation.resume(returning: nil)
                    }
                }
                try process.run()
            } catch {
                logger.error("Failed to launch FFmpeg: \(error.localizedDescription)")
                continuation.resume(returning: nil)
            }
        }
    }

    private static func resolveFFmpegPath() -> String? {
        ffmpegPaths.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    // MARK: - AVFoundation Generation

    private static func generateWithAVFoundation(videoURL: URL, thumbnailURL: URL, timeSeconds: Double) async -> URL? {
        let asset = AVURLAsset(url: videoURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: thumbnailWidth, height: thumbnailHeight)

        let time = CMTime(seconds: timeSeconds, preferredTimescale: 600)

        do {
            let (cgImage, _) = try await generator.image(at: time)
            return writeJPEG(cgImage: cgImage, to: thumbnailURL)
        } catch {
            // If the requested time exceeds duration, try the first frame
            logger.warning("Failed at \(timeSeconds)s, retrying at 0s: \(error.localizedDescription)")
            do {
                let (cgImage, _) = try await generator.image(at: .zero)
                return writeJPEG(cgImage: cgImage, to: thumbnailURL)
            } catch {
                logger.error("AVAssetImageGenerator failed: \(error.localizedDescription)")
                return nil
            }
        }
    }

    private static func writeJPEG(cgImage: CGImage, to url: URL) -> URL? {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil) else {
            logger.error("Failed to create CGImageDestination")
            return nil
        }

        let options: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: jpegQuality
        ]
        CGImageDestinationAddImage(destination, cgImage, options as CFDictionary)

        if CGImageDestinationFinalize(destination) {
            logger.info("Thumbnail generated via AVFoundation: \(url.path)")
            return url
        } else {
            logger.error("Failed to finalize JPEG write")
            return nil
        }
    }
}
