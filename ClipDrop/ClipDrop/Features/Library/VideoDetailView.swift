import SwiftUI
import SwiftData
import AVKit

// MARK: - Video Detail View

struct VideoDetailView: View {

    // MARK: - Properties

    @Bindable var video: Video

    @Environment(\.modelContext) private var modelContext

    @State private var isEditing: Bool = false
    @State private var editableTitle: String = ""
    @State private var isUploading: Bool = false
    @State private var uploadProgress: Double = 0.0
    @State private var showDeleteConfirmation: Bool = false

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xl) {
                playerSection
                titleSection
                metadataSection
                actionsSection
                shareLinkSection
            }
            .padding(DesignTokens.Spacing.xl)
        }
        .frame(minWidth: 360)
        .alert("Delete Recording", isPresented: $showDeleteConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                deleteVideo()
            }
        } message: {
            Text("Are you sure you want to delete "\(video.title)"? This cannot be undone.")
        }
    }

    // MARK: - Player

    private var playerSection: some View {
        VideoPlayerView(fileURL: URL(fileURLWithPath: video.filePath))
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.CornerRadius.lg))
    }

    // MARK: - Title

    private var titleSection: some View {
        HStack {
            if isEditing {
                TextField("Title", text: $editableTitle, onCommit: {
                    commitTitleEdit()
                })
                .textFieldStyle(.plain)
                .font(DesignTokens.Fonts.title)
                .onSubmit { commitTitleEdit() }

                Button("Done") {
                    commitTitleEdit()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            } else {
                Text(video.title)
                    .font(DesignTokens.Fonts.title)
                    .lineLimit(2)

                Spacer()

                Button {
                    editableTitle = video.title
                    isEditing = true
                } label: {
                    Image(systemName: "pencil")
                        .foregroundStyle(DesignTokens.Colors.secondaryText)
                }
                .buttonStyle(.plain)
                .help("Rename")
            }
        }
    }

    // MARK: - Metadata

    private var metadataSection: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
            Text("Details")
                .font(DesignTokens.Fonts.headline)
                .foregroundStyle(DesignTokens.Colors.secondaryText)

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), alignment: .leading),
                    GridItem(.flexible(), alignment: .leading)
                ],
                alignment: .leading,
                spacing: DesignTokens.Spacing.md
            ) {
                metadataItem(label: "Duration", value: formattedDuration)
                metadataItem(label: "Resolution", value: video.resolution ?? "Unknown")
                metadataItem(label: "File Size", value: formattedFileSize)
                metadataItem(label: "Views", value: "\(video.viewCount)")
                metadataItem(label: "Created", value: formattedDate)
                metadataItem(label: "Status", value: video.status.rawValue.capitalized)
            }
        }
        .padding(DesignTokens.Spacing.lg)
        .background(DesignTokens.Colors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.CornerRadius.md))
    }

    private func metadataItem(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs) {
            Text(label)
                .font(DesignTokens.Fonts.caption)
                .foregroundStyle(DesignTokens.Colors.tertiaryText)
            Text(value)
                .font(DesignTokens.Fonts.body)
        }
    }

    // MARK: - Actions

    private var actionsSection: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
            Text("Actions")
                .font(DesignTokens.Fonts.headline)
                .foregroundStyle(DesignTokens.Colors.secondaryText)

            HStack(spacing: DesignTokens.Spacing.md) {
                // Upload to Drive
                Button {
                    uploadToDrive()
                } label: {
                    Label(
                        video.isUploaded ? "Uploaded" : "Upload to Drive",
                        systemImage: video.isUploaded ? "checkmark.icloud.fill" : "icloud.and.arrow.up"
                    )
                }
                .buttonStyle(.borderedProminent)
                .disabled(isUploading || video.isUploaded)

                // Copy Link
                if let link = video.driveShareLink, !link.isEmpty {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(link, forType: .string)
                    } label: {
                        Label("Copy Link", systemImage: "link")
                    }
                    .buttonStyle(.bordered)
                }

                // Reveal in Finder
                Button {
                    let url = URL(fileURLWithPath: video.filePath)
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                } label: {
                    Label("Reveal in Finder", systemImage: "folder")
                }
                .buttonStyle(.bordered)

                Spacer()

                // Delete
                Button(role: .destructive) {
                    showDeleteConfirmation = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                .buttonStyle(.bordered)
            }

            // Upload progress
            if isUploading {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    ProgressView(value: uploadProgress)
                        .progressViewStyle(.linear)
                    Text("Uploading… \(Int(uploadProgress * 100))%")
                        .font(DesignTokens.Fonts.caption)
                        .foregroundStyle(DesignTokens.Colors.secondaryText)
                }
                .transition(.opacity)
            }
        }
    }

    // MARK: - Share Link

    @ViewBuilder
    private var shareLinkSection: some View {
        if let link = video.driveShareLink, !link.isEmpty {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                Text("Share Link")
                    .font(DesignTokens.Fonts.headline)
                    .foregroundStyle(DesignTokens.Colors.secondaryText)

                HStack {
                    Text(link)
                        .font(DesignTokens.Fonts.body)
                        .foregroundStyle(DesignTokens.Colors.accentPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)

                    Spacer()

                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(link, forType: .string)
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Copy to clipboard")
                }
                .padding(DesignTokens.Spacing.md)
                .background(DesignTokens.Colors.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.CornerRadius.md))
            }
        }
    }

    // MARK: - Formatting

    private var formattedDuration: String {
        guard let seconds = video.durationSeconds else { return "Unknown" }
        let total = Int(seconds)
        let m = total / 60
        let s = total % 60
        return String(format: "%d:%02d", m, s)
    }

    private var formattedFileSize: String {
        guard let bytes = video.fileSize else { return "Unknown" }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }

    private var formattedDate: String {
        video.createdAt.formatted(
            date: .abbreviated,
            time: .shortened
        )
    }

    // MARK: - Actions

    private func commitTitleEdit() {
        let trimmed = editableTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            video.title = trimmed
            video.updatedAt = Date()
        }
        isEditing = false
    }

    private func uploadToDrive() {
        guard !isUploading, !video.isUploaded else { return }
        isUploading = true
        uploadProgress = 0.0

        // Simulated upload progress. Replace with real Google Drive upload logic.
        Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { timer in
            DispatchQueue.main.async {
                uploadProgress += 0.1
                if uploadProgress >= 1.0 {
                    timer.invalidate()
                    video.isUploaded = true
                    video.driveShareLink = "https://drive.google.com/file/d/\(video.shortId)/view"
                    video.updatedAt = Date()
                    isUploading = false
                }
            }
        }
    }

    private func deleteVideo() {
        let fileURL = URL(fileURLWithPath: video.filePath)
        try? FileManager.default.removeItem(at: fileURL)
        if let thumbPath = video.thumbnailPath {
            try? FileManager.default.removeItem(at: URL(fileURLWithPath: thumbPath))
        }
        modelContext.delete(video)
    }
}

// MARK: - Preview

#Preview {
    let video = Video(
        shortId: "abc123",
        title: "Demo Recording",
        filePath: "/tmp/test.mov",
        recordingMode: .screenAndCamera
    )
    VideoDetailView(video: video)
        .frame(width: 500, height: 700)
}
