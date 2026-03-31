import AppKit
import AVFoundation
import Foundation
import os

// MARK: - File Info

/// Metadata about a recorded video file.
struct FileInfo {
    /// File size in bytes.
    let size: Int64
    /// Duration in seconds.
    let duration: Double
    /// Resolution as a human-readable string (e.g. "1920x1080").
    let resolution: String
    /// Video codec identifier (e.g. "avc1", "hvc1").
    let codec: String
}

// MARK: - Export Service

final class ExportService {

    // MARK: Singleton

    static let shared = ExportService()

    // MARK: Properties

    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.clipdrop", category: "ExportService")
    private let fileManager = FileManager.default

    // MARK: Initialization

    private init() {}

    // MARK: - Public API

    /// Reveals the video file in Finder.
    func exportToFinder(videoURL: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([videoURL])
    }

    /// Copies the video file to ~/Desktop with the given title as filename.
    ///
    /// - Parameters:
    ///   - videoURL: The source video URL.
    ///   - title: The desired filename (without extension). The original file extension is preserved.
    /// - Throws: An error if the copy operation fails.
    func exportToDesktop(videoURL: URL, title: String) throws {
        let desktopURL = fileManager.urls(for: .desktopDirectory, in: .userDomainMask).first!
        let fileExtension = videoURL.pathExtension.isEmpty ? "mp4" : videoURL.pathExtension
        let sanitizedTitle = title
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let destinationURL = desktopURL.appendingPathComponent("\(sanitizedTitle).\(fileExtension)")
        try exportCopy(videoURL: videoURL, destinationURL: destinationURL)
    }

    /// Presents the system sharing sheet for the given video file.
    ///
    /// - Parameters:
    ///   - videoURL: The URL of the video file to share.
    ///   - view: The view from which the sharing service picker is presented.
    func shareViaSystemSheet(videoURL: URL, from view: NSView) {
        let picker = NSSharingServicePicker(items: [videoURL])
        picker.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
    }

    /// Copies the video file to the specified destination.
    ///
    /// - Parameters:
    ///   - videoURL: The source video URL.
    ///   - destinationURL: The target location for the copy.
    /// - Throws: An error if the copy operation fails.
    func exportCopy(videoURL: URL, destinationURL: URL) throws {
        // Remove existing file at destination to allow overwrite
        if fileManager.fileExists(atPath: destinationURL.path) {
            try fileManager.removeItem(at: destinationURL)
        }

        // Ensure the destination directory exists
        let destinationDirectory = destinationURL.deletingLastPathComponent()
        if !fileManager.fileExists(atPath: destinationDirectory.path) {
            try fileManager.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)
        }

        try fileManager.copyItem(at: videoURL, to: destinationURL)
        logger.info("Exported video to: \(destinationURL.path)")
    }

    /// Retrieves metadata about the video file at the given URL.
    ///
    /// - Parameter url: The URL of the video file.
    /// - Returns: A `FileInfo` struct with the file's size, duration, resolution, and codec.
    func getFileInfo(at url: URL) async -> FileInfo {
        let size = fileSize(at: url)
        let asset = AVURLAsset(url: url)

        async let durationValue = loadDuration(asset: asset)
        async let trackInfo = loadTrackInfo(asset: asset)

        let duration = await durationValue
        let (resolution, codec) = await trackInfo

        return FileInfo(
            size: size,
            duration: duration,
            resolution: resolution,
            codec: codec
        )
    }

    // MARK: - Private Helpers

    private func fileSize(at url: URL) -> Int64 {
        do {
            let attributes = try fileManager.attributesOfItem(atPath: url.path)
            return attributes[.size] as? Int64 ?? 0
        } catch {
            logger.error("Failed to read file size: \(error.localizedDescription)")
            return 0
        }
    }

    private func loadDuration(asset: AVURLAsset) async -> Double {
        do {
            let duration = try await asset.load(.duration)
            return CMTimeGetSeconds(duration)
        } catch {
            logger.error("Failed to load duration: \(error.localizedDescription)")
            return 0
        }
    }

    private func loadTrackInfo(asset: AVURLAsset) async -> (resolution: String, codec: String) {
        do {
            let tracks = try await asset.loadTracks(withMediaType: .video)
            guard let track = tracks.first else {
                return ("unknown", "unknown")
            }

            let naturalSize = try await track.load(.naturalSize)
            let width = Int(naturalSize.width)
            let height = Int(naturalSize.height)
            let resolution = "\(width)x\(height)"

            let formatDescriptions = try await track.load(.formatDescriptions)
            let codec: String
            if let formatDescription = formatDescriptions.first {
                let fourCC = CMFormatDescriptionGetMediaSubType(formatDescription)
                codec = fourCharCodeToString(fourCC)
            } else {
                codec = "unknown"
            }

            return (resolution, codec)
        } catch {
            logger.error("Failed to load track info: \(error.localizedDescription)")
            return ("unknown", "unknown")
        }
    }

    private func fourCharCodeToString(_ code: FourCharCode) -> String {
        let bytes: [UInt8] = [
            UInt8((code >> 24) & 0xFF),
            UInt8((code >> 16) & 0xFF),
            UInt8((code >> 8) & 0xFF),
            UInt8(code & 0xFF)
        ]
        return String(bytes.map { Character(UnicodeScalar($0)) })
    }
}
