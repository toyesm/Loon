import SwiftUI
import SwiftData

// MARK: - Video Card View

struct VideoCardView: View {

    // MARK: - Properties

    let video: Video

    @Environment(\.modelContext) private var modelContext
    @State private var isHovering: Bool = false

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            thumbnailView
            metadataView
        }
        .background(DesignTokens.Colors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.CornerRadius.lg))
        .shadow(
            color: DesignTokens.Shadows.cardColor,
            radius: DesignTokens.Shadows.cardRadius
        )
        .scaleEffect(isHovering ? DesignTokens.Card.hoverScale : 1.0)
        .animation(
            .easeInOut(duration: DesignTokens.Card.animationDuration),
            value: isHovering
        )
        .onHover { hovering in
            isHovering = hovering
        }
        .contextMenu {
            contextMenuItems
        }
    }

    // MARK: - Thumbnail

    private var thumbnailView: some View {
        ZStack(alignment: .bottomTrailing) {
            thumbnailImage
                .aspectRatio(
                    DesignTokens.Card.thumbnailAspectRatio,
                    contentMode: .fill
                )
                .clipped()

            // Duration badge
            if let seconds = video.durationSeconds {
                durationBadge(seconds: seconds)
                    .padding(DesignTokens.Spacing.sm)
            }

            // Upload indicator
            if video.isUploaded {
                uploadBadge
                    .padding(DesignTokens.Spacing.sm)
                    .frame(maxWidth: .infinity, alignment: .topTrailing)
            }
        }
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: DesignTokens.CornerRadius.lg,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: DesignTokens.CornerRadius.lg
            )
        )
    }

    @ViewBuilder
    private var thumbnailImage: some View {
        if let thumbPath = video.thumbnailPath {
            let url = URL(fileURLWithPath: thumbPath)
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                case .failure:
                    placeholderThumbnail
                case .empty:
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(nsColor: .separatorColor))
                @unknown default:
                    placeholderThumbnail
                }
            }
        } else {
            placeholderThumbnail
        }
    }

    private var placeholderThumbnail: some View {
        ZStack {
            Color(nsColor: .separatorColor)
            Image(systemName: "play.rectangle.fill")
                .font(.system(size: 32))
                .foregroundStyle(DesignTokens.Colors.tertiaryText)
        }
    }

    // MARK: - Badges

    private func durationBadge(seconds: Double) -> some View {
        Text(formattedDuration(seconds))
            .font(DesignTokens.Fonts.badge)
            .foregroundStyle(DesignTokens.Colors.badgeText)
            .padding(.horizontal, DesignTokens.Spacing.xs)
            .padding(.vertical, DesignTokens.Spacing.xxs)
            .background(DesignTokens.Colors.badgeBackground)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.CornerRadius.sm))
    }

    private var uploadBadge: some View {
        Image(systemName: "checkmark.icloud.fill")
            .font(.system(size: 14))
            .foregroundStyle(DesignTokens.Colors.badgeText)
            .padding(DesignTokens.Spacing.xs)
            .background(DesignTokens.Colors.badgeBackground)
            .clipShape(Circle())
    }

    // MARK: - Metadata

    private var metadataView: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            Text(video.title)
                .font(DesignTokens.Fonts.headline)
                .lineLimit(1)
                .truncationMode(.tail)

            HStack(spacing: DesignTokens.Spacing.sm) {
                // View count
                Label("\(video.viewCount)", systemImage: "eye")
                    .font(DesignTokens.Fonts.caption)
                    .foregroundStyle(DesignTokens.Colors.secondaryText)

                Spacer()

                // Relative date
                Text(relativeDate(video.createdAt))
                    .font(DesignTokens.Fonts.caption)
                    .foregroundStyle(DesignTokens.Colors.secondaryText)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.bottom, DesignTokens.Spacing.md)
        .padding(.top, DesignTokens.Spacing.xs)
    }

    // MARK: - Context Menu

    @ViewBuilder
    private var contextMenuItems: some View {
        Button {
            // Rename is a no-op at the card level; handled by selecting the
            // card and editing the title in the detail view.
        } label: {
            Label("Rename", systemImage: "pencil")
        }

        if let link = video.driveShareLink, !link.isEmpty {
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(link, forType: .string)
            } label: {
                Label("Copy Share Link", systemImage: "link")
            }
        }

        Divider()

        Button {
            let url = URL(fileURLWithPath: video.filePath)
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } label: {
            Label("Reveal in Finder", systemImage: "folder")
        }

        Divider()

        Button(role: .destructive) {
            let fileURL = URL(fileURLWithPath: video.filePath)
            try? FileManager.default.removeItem(at: fileURL)
            if let thumbPath = video.thumbnailPath {
                try? FileManager.default.removeItem(at: URL(fileURLWithPath: thumbPath))
            }
            modelContext.delete(video)
        } label: {
            Label("Delete", systemImage: "trash")
        }
    }

    // MARK: - Formatting Helpers

    private func formattedDuration(_ seconds: Double) -> String {
        let totalSeconds = Int(seconds)
        let minutes = totalSeconds / 60
        let secs = totalSeconds % 60
        return String(format: "%d:%02d", minutes, secs)
    }

    private func relativeDate(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: .now)
    }
}

// MARK: - Preview

#Preview {
    let video = Video(
        shortId: "abc123",
        title: "My First Recording",
        filePath: "/tmp/test.mov",
        recordingMode: .screenAndCamera
    )
    VideoCardView(video: video)
        .frame(width: 280)
        .padding()
}
