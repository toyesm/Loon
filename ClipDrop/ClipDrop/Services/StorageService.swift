import Foundation
import os

// MARK: - Storage Service

final class StorageService {

    // MARK: Singleton

    static let shared = StorageService()

    // MARK: Properties

    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.clipdrop", category: "StorageService")
    private let fileManager = FileManager.default

    /// The root directory where all recordings are stored.
    /// Defaults to ~/Library/Application Support/ClipDrop/recordings/
    /// but can be overridden by a user-configurable storage location.
    /// Auto-creates the directory if it does not exist.
    var recordingsDirectory: URL {
        let url: URL
        if let customPath = UserDefaults.standard.string(forKey: "customStorageLocation"),
           !customPath.isEmpty {
            url = URL(fileURLWithPath: customPath, isDirectory: true)
        } else {
            url = defaultRecordingsDirectory
        }
        ensureDirectoryExists(at: url)
        return url
    }

    private var defaultRecordingsDirectory: URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport
            .appendingPathComponent("ClipDrop", isDirectory: true)
            .appendingPathComponent("recordings", isDirectory: true)
    }

    // MARK: Initialization

    private init() {
        ensureDirectoryExists(at: recordingsDirectory)
    }

    // MARK: - Public API

    /// Creates a recording directory for the given short ID and returns its URL.
    /// The directory is created at `recordingsDirectory/<shortId>/`.
    @discardableResult
    func createRecordingDirectory(shortId: String) -> URL {
        let directory = recordingsDirectory.appendingPathComponent(shortId, isDirectory: true)
        ensureDirectoryExists(at: directory)
        return directory
    }

    /// Deletes the entire recording directory for the given short ID.
    /// - Throws: An error if the directory exists but cannot be removed.
    func deleteRecording(shortId: String) throws {
        let directory = videoDirectory(for: shortId)
        guard fileManager.fileExists(atPath: directory.path) else {
            logger.warning("Recording directory does not exist for shortId: \(shortId)")
            return
        }
        try fileManager.removeItem(at: directory)
        logger.info("Deleted recording directory for shortId: \(shortId)")
    }

    /// Returns the directory URL for a specific recording: `recordings/<shortId>/`.
    func videoDirectory(for shortId: String) -> URL {
        recordingsDirectory.appendingPathComponent(shortId, isDirectory: true)
    }

    /// Returns the canonical video file URL: `recordings/<shortId>/video.mp4`.
    func videoFileURL(for shortId: String) -> URL {
        videoDirectory(for: shortId).appendingPathComponent("video.mp4")
    }

    /// Calculates the total disk usage of all recordings in bytes.
    func diskUsage() -> Int64 {
        let rootPath = recordingsDirectory.path
        guard fileManager.fileExists(atPath: rootPath) else { return 0 }

        var totalSize: Int64 = 0
        guard let enumerator = fileManager.enumerator(
            at: recordingsDirectory,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles],
            errorHandler: { [weak self] url, error in
                self?.logger.error("Disk usage enumeration error at \(url.path): \(error.localizedDescription)")
                return true
            }
        ) else {
            return 0
        }

        for case let fileURL as URL in enumerator {
            do {
                let resourceValues = try fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
                if resourceValues.isRegularFile == true, let fileSize = resourceValues.fileSize {
                    totalSize += Int64(fileSize)
                }
            } catch {
                logger.error("Failed to read file size for \(fileURL.path): \(error.localizedDescription)")
            }
        }

        return totalSize
    }

    /// Updates the custom storage location. Pass `nil` to revert to the default.
    func setCustomStorageLocation(_ path: String?) {
        if let path {
            UserDefaults.standard.set(path, forKey: "customStorageLocation")
            ensureDirectoryExists(at: URL(fileURLWithPath: path, isDirectory: true))
            logger.info("Custom storage location set to: \(path)")
        } else {
            UserDefaults.standard.removeObject(forKey: "customStorageLocation")
            ensureDirectoryExists(at: defaultRecordingsDirectory)
            logger.info("Reverted to default storage location")
        }
    }

    // MARK: - Private Helpers

    private func ensureDirectoryExists(at url: URL) {
        guard !fileManager.fileExists(atPath: url.path) else { return }
        do {
            try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
            logger.info("Created directory: \(url.path)")
        } catch {
            logger.error("Failed to create directory at \(url.path): \(error.localizedDescription)")
        }
    }
}
