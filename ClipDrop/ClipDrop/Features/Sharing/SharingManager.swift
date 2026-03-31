import Foundation
import AppKit

// MARK: - Share Method

enum ShareMethod: String, CaseIterable, Identifiable {
    case googleDrive = "Google Drive"
    case systemShare = "System Share"
    case copyFile = "Copy File"

    var id: String { rawValue }
}

// MARK: - Sharing Manager

@Observable
final class SharingManager {

    // MARK: - Properties

    var isUploading: Bool = false
    var uploadProgress: Double = 0.0
    var shareLink: String?
    var error: SharingError?

    private let driveService: GoogleDriveService

    // MARK: - Initialization

    init(driveService: GoogleDriveService = GoogleDriveService()) {
        self.driveService = driveService
    }

    // MARK: - Share Recording

    @MainActor
    func shareRecording(video: Video, via method: ShareMethod) async {
        error = nil
        shareLink = nil

        switch method {
        case .googleDrive:
            await shareViaGoogleDrive(video: video)

        case .systemShare:
            shareViaSystemShare(video: video)

        case .copyFile:
            copyFileToClipboard(video: video)
        }
    }

    // MARK: - Google Drive

    @MainActor
    private func shareViaGoogleDrive(video: Video) async {
        let fileURL = URL(fileURLWithPath: video.filePath)

        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            error = .fileNotFound(video.filePath)
            return
        }

        do {
            // Authenticate if needed
            if !driveService.isAuthenticated {
                try await driveService.authenticate()
            }

            isUploading = true
            uploadProgress = 0.0

            // Start a background observation of upload progress
            let progressTask = Task { [weak self] in
                guard let self else { return }
                while !Task.isCancelled && self.isUploading {
                    self.uploadProgress = self.driveService.uploadProgress
                    try? await Task.sleep(for: .milliseconds(100))
                }
            }

            let link = try await driveService.uploadAndShare(
                fileURL: fileURL,
                title: video.title
            )

            progressTask.cancel()

            // Update the Video model
            video.driveShareLink = link
            video.driveFileId = extractFileId(from: link)
            video.isUploaded = true
            video.updatedAt = Date()

            shareLink = link
            isUploading = false
            uploadProgress = 1.0

            // Copy link to clipboard automatically
            copyLinkToClipboard(link)

        } catch let driveError as GoogleDriveError {
            isUploading = false
            uploadProgress = 0.0
            error = .uploadFailed(driveError.localizedDescription)
        } catch {
            isUploading = false
            uploadProgress = 0.0
            self.error = .uploadFailed(error.localizedDescription)
        }
    }

    // MARK: - System Share

    @MainActor
    private func shareViaSystemShare(video: Video) {
        let fileURL = URL(fileURLWithPath: video.filePath)

        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            error = .fileNotFound(video.filePath)
            return
        }

        let picker = NSSharingServicePicker(items: [fileURL])

        guard let window = NSApplication.shared.keyWindow,
              let contentView = window.contentView else {
            error = .systemShareFailed("No active window available to present the share sheet.")
            return
        }

        let frame = contentView.bounds
        let centerRect = NSRect(
            x: frame.midX - 1,
            y: frame.midY - 1,
            width: 2,
            height: 2
        )

        picker.show(relativeTo: centerRect, of: contentView, preferredEdge: .minY)
    }

    // MARK: - Copy File

    @MainActor
    private func copyFileToClipboard(video: Video) {
        let fileURL = URL(fileURLWithPath: video.filePath)

        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            error = .fileNotFound(video.filePath)
            return
        }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([fileURL as NSURL])
    }

    // MARK: - Helpers

    func copyLinkToClipboard(_ link: String? = nil) {
        let linkToCopy = link ?? shareLink
        guard let linkToCopy else { return }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(linkToCopy, forType: .string)
    }

    private func extractFileId(from link: String) -> String? {
        // Expected format: https://drive.google.com/file/d/<fileId>/view?usp=sharing
        guard let url = URL(string: link) else { return nil }
        let components = url.pathComponents
        guard let dIndex = components.firstIndex(of: "d"),
              dIndex + 1 < components.count else {
            return nil
        }
        return components[dIndex + 1]
    }
}

// MARK: - Sharing Error

enum SharingError: LocalizedError, Equatable {
    case fileNotFound(String)
    case uploadFailed(String)
    case systemShareFailed(String)

    var errorDescription: String? {
        switch self {
        case .fileNotFound(let path):
            return "Recording file not found at \(path)."
        case .uploadFailed(let reason):
            return "Upload failed: \(reason)"
        case .systemShareFailed(let reason):
            return "System share failed: \(reason)"
        }
    }
}
