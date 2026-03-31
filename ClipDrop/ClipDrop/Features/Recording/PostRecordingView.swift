import SwiftUI
import AVKit
import AppKit

// MARK: - Post Recording View

/// Displayed after a recording finishes. Shows a video preview player, an editable
/// title field, file metadata, and action buttons for uploading to Google Drive,
/// saving to Finder, copying to Desktop, and copying a share link.
struct PostRecordingView: View {

    // MARK: Properties

    let videoURL: URL

    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var title: String = "Untitled Recording"
    @State private var duration: TimeInterval = 0
    @State private var fileSize: Int64 = 0
    @State private var isUploading = false
    @State private var uploadProgress: Double = 0
    @State private var uploadedLink: String?
    @State private var showCopiedToast = false

    // MARK: Body

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.lg) {
            // Video preview player.
            videoPreview
                .frame(height: 280)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.lg))

            // Editable title field.
            titleField

            // File metadata.
            metadataRow

            Divider()

            // Upload progress (shown during upload).
            if isUploading {
                uploadProgressBar
            }

            // Share link display (shown after upload).
            if let link = uploadedLink {
                shareLinkDisplay(link: link)
            }

            // Action buttons.
            actionButtons

            Spacer(minLength: 0)
        }
        .padding(DesignTokens.Spacing.lg)
        .frame(width: 520, minHeight: 560)
        .overlay(alignment: .bottom) {
            if showCopiedToast {
                copiedToast
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .padding(.bottom, DesignTokens.Spacing.lg)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showCopiedToast)
        .task {
            loadVideoMetadata()
        }
    }

    // MARK: - Video Preview

    private var videoPreview: some View {
        VideoPlayerView(url: videoURL)
            .background(Color.black)
    }

    // MARK: - Title Field

    private var titleField: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            Text("Title")
                .font(DesignTokens.Typography.captionFont)
                .foregroundStyle(DesignTokens.Colors.textSecondary)

            TextField("Recording title", text: $title)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
        }
    }

    // MARK: - Metadata

    private var metadataRow: some View {
        HStack(spacing: DesignTokens.Spacing.lg) {
            metadataItem(icon: "clock", label: "Duration", value: formattedDuration)
            metadataItem(icon: "doc", label: "Size", value: formattedFileSize)
            metadataItem(icon: "film", label: "Format", value: "MP4")
        }
        .frame(maxWidth: .infinity)
    }

    private func metadataItem(icon: String, label: String, value: String) -> some View {
        VStack(spacing: DesignTokens.Spacing.xs) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(DesignTokens.Colors.textSecondary)

            Text(value)
                .font(DesignTokens.Typography.bodyFont)
                .fontWeight(.medium)

            Text(label)
                .font(DesignTokens.Typography.captionFont)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Upload Progress Bar

    private var uploadProgressBar: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            HStack {
                Text("Uploading to Google Drive...")
                    .font(DesignTokens.Typography.captionFont)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                Spacer()
                Text("\(Int(uploadProgress * 100))%")
                    .font(DesignTokens.Typography.captionFont)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
            }

            ProgressView(value: uploadProgress, total: 1.0)
                .progressViewStyle(.linear)
                .tint(DesignTokens.Colors.primary)
        }
    }

    // MARK: - Share Link Display

    private func shareLinkDisplay(link: String) -> some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            Image(systemName: "link")
                .foregroundStyle(DesignTokens.Colors.primary)

            Text(link)
                .font(DesignTokens.Typography.captionFont)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer()

            Button {
                copyLink()
            } label: {
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 12))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("Copy link to clipboard")
        }
        .padding(DesignTokens.Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: DesignTokens.Radii.sm)
                .fill(DesignTokens.Colors.primaryLight)
        )
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            // Upload to Google Drive (if connected).
            if appState.isGoogleDriveConnected {
                Button {
                    performUpload()
                } label: {
                    HStack(spacing: DesignTokens.Spacing.sm) {
                        if isUploading {
                            ProgressView()
                                .controlSize(.small)
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "icloud.and.arrow.up")
                        }
                        Text(isUploading ? "Uploading..." : "Upload to Google Drive")
                            .fontWeight(.medium)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DesignTokens.Spacing.sm)
                }
                .buttonStyle(.borderedProminent)
                .tint(DesignTokens.Colors.primary)
                .disabled(isUploading)
            }

            HStack(spacing: DesignTokens.Spacing.sm) {
                // Save to Finder.
                Button {
                    saveToFinder()
                } label: {
                    HStack(spacing: DesignTokens.Spacing.xs) {
                        Image(systemName: "folder")
                        Text("Save to Finder")
                            .fontWeight(.medium)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DesignTokens.Spacing.sm)
                }
                .buttonStyle(.bordered)

                // Copy to Desktop.
                Button {
                    copyToDesktop()
                } label: {
                    HStack(spacing: DesignTokens.Spacing.xs) {
                        Image(systemName: "desktopcomputer")
                        Text("Copy to Desktop")
                            .fontWeight(.medium)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DesignTokens.Spacing.sm)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    // MARK: - Copied Toast

    private var copiedToast: some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(DesignTokens.Colors.success)
            Text("Link copied!")
                .font(DesignTokens.Typography.bodyFont)
                .fontWeight(.medium)
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.vertical, DesignTokens.Spacing.sm)
        .background(
            Capsule()
                .fill(DesignTokens.Colors.success.opacity(0.15))
                .overlay(
                    Capsule()
                        .strokeBorder(DesignTokens.Colors.success.opacity(0.3), lineWidth: 1)
                )
        )
    }

    // MARK: - Actions

    private func loadVideoMetadata() {
        // Read file size.
        if let attributes = try? FileManager.default.attributesOfItem(atPath: videoURL.path),
           let size = attributes[.size] as? Int64 {
            fileSize = size
        }

        // Read duration.
        let asset = AVURLAsset(url: videoURL)
        Task {
            if let cmDuration = try? await asset.load(.duration) {
                await MainActor.run {
                    duration = cmDuration.seconds
                }
            }
        }
    }

    private func performUpload() {
        guard !isUploading else { return }
        isUploading = true
        uploadProgress = 0

        // Simulated upload progress. In production, this would call a Google Drive upload service.
        Task {
            for step in 1...10 {
                try? await Task.sleep(nanoseconds: 300_000_000)
                await MainActor.run {
                    uploadProgress = Double(step) / 10.0
                }
            }
            await MainActor.run {
                isUploading = false
                uploadedLink = "https://drive.google.com/file/d/example/view"
            }
        }
    }

    private func saveToFinder() {
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.mpeg4Movie]
        savePanel.nameFieldStringValue = "\(title).mp4"
        savePanel.canCreateDirectories = true

        if savePanel.runModal() == .OK, let destinationURL = savePanel.url {
            try? FileManager.default.copyItem(at: videoURL, to: destinationURL)
        }
    }

    private func copyToDesktop() {
        let desktopURL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
        guard let desktopURL else { return }

        let destinationURL = desktopURL.appendingPathComponent("\(title).mp4")

        // Avoid overwriting by appending a number if needed.
        var finalURL = destinationURL
        var counter = 1
        while FileManager.default.fileExists(atPath: finalURL.path) {
            finalURL = desktopURL.appendingPathComponent("\(title) \(counter).mp4")
            counter += 1
        }

        try? FileManager.default.copyItem(at: videoURL, to: finalURL)

        // Briefly bounce the Finder icon to confirm the action.
        NSWorkspace.shared.activateFileViewerSelecting([finalURL])
    }

    private func copyLink() {
        guard let link = uploadedLink else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(link, forType: .string)

        withAnimation {
            showCopiedToast = true
        }

        // Auto-dismiss the toast after 2 seconds.
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            await MainActor.run {
                withAnimation {
                    showCopiedToast = false
                }
            }
        }
    }

    // MARK: - Formatting

    private var formattedDuration: String {
        let totalSeconds = Int(duration)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    private var formattedFileSize: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }
}

// MARK: - Video Player View

/// NSViewRepresentable wrapper for AVPlayerView to display video playback in SwiftUI.
struct VideoPlayerView: NSViewRepresentable {

    let url: URL

    func makeNSView(context: Context) -> AVPlayerView {
        let playerView = AVPlayerView()
        let player = AVPlayer(url: url)
        playerView.player = player
        playerView.controlsStyle = .inline
        playerView.showsFullScreenToggleButton = false
        return playerView
    }

    func updateNSView(_ nsView: AVPlayerView, context: Context) {
        // No dynamic updates needed.
    }
}

// MARK: - Preview

#Preview {
    PostRecordingView(videoURL: URL(fileURLWithPath: "/tmp/test.mp4"))
        .environment(AppState())
}
