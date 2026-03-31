import SwiftUI
import SwiftData

// MARK: - Sort Option

enum LibrarySortOption: String, CaseIterable, Identifiable {
    case date = "Date"
    case duration = "Duration"
    case views = "Views"

    var id: String { rawValue }
}

// MARK: - Library View

struct LibraryView: View {

    // MARK: - Environment

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    // MARK: - Query

    @Query(sort: \Video.createdAt, order: .reverse)
    private var allVideos: [Video]

    // MARK: - State

    @State private var searchText: String = ""
    @State private var sortOption: LibrarySortOption = .date
    @State private var selectedVideo: Video?

    // MARK: - Computed

    private var filteredVideos: [Video] {
        let base: [Video]
        if searchText.isEmpty {
            base = allVideos
        } else {
            let query = searchText.localizedLowercase
            base = allVideos.filter { $0.title.localizedLowercase.contains(query) }
        }

        switch sortOption {
        case .date:
            return base.sorted { $0.createdAt > $1.createdAt }
        case .duration:
            return base.sorted { ($0.durationSeconds ?? 0) > ($1.durationSeconds ?? 0) }
        case .views:
            return base.sorted { $0.viewCount > $1.viewCount }
        }
    }

    private let columns = Array(
        repeating: GridItem(
            .adaptive(minimum: DesignTokens.Grid.minimumItemWidth),
            spacing: DesignTokens.Grid.itemSpacing
        ),
        count: DesignTokens.Grid.defaultColumnCount
    )

    // MARK: - Body

    var body: some View {
        NavigationSplitView {
            sidebarContent
        } detail: {
            detailContent
        }
    }

    // MARK: - Sidebar / Main List

    @ViewBuilder
    private var sidebarContent: some View {
        Group {
            if filteredVideos.isEmpty {
                emptyState
            } else {
                gridContent
            }
        }
        .frame(minWidth: 600)
        .searchable(text: $searchText, prompt: "Search recordings…")
        .toolbar { toolbarItems }
    }

    @ViewBuilder
    private var gridContent: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: DesignTokens.Grid.itemSpacing) {
                ForEach(filteredVideos) { video in
                    VideoCardView(video: video)
                        .onTapGesture {
                            selectedVideo = video
                        }
                        .contextMenu {
                            videoContextMenu(for: video)
                        }
                }
            }
            .padding(DesignTokens.Spacing.lg)
        }
    }

    // MARK: - Detail

    @ViewBuilder
    private var detailContent: some View {
        if let video = selectedVideo {
            VideoDetailView(video: video)
        } else {
            placeholderDetail
        }
    }

    private var placeholderDetail: some View {
        VStack(spacing: DesignTokens.Spacing.md) {
            Image(systemName: "play.rectangle")
                .font(.system(size: 48))
                .foregroundStyle(DesignTokens.Colors.tertiaryText)
            Text("Select a recording to view details")
                .font(DesignTokens.Fonts.body)
                .foregroundStyle(DesignTokens.Colors.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: DesignTokens.Spacing.lg) {
            Image(systemName: "rectangle.stack.badge.play")
                .font(.system(size: 56))
                .foregroundStyle(DesignTokens.Colors.tertiaryText)

            Text("No Recordings Yet")
                .font(DesignTokens.Fonts.title)

            Text("Click "New Recording" to capture your first screen recording.")
                .font(DesignTokens.Fonts.body)
                .foregroundStyle(DesignTokens.Colors.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 300)

            Button {
                appState.startRecording()
            } label: {
                Label("New Recording", systemImage: "record.circle")
            }
            .controlSize(.large)
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button {
                appState.startRecording()
            } label: {
                Label("New Recording", systemImage: "record.circle")
            }
            .help("Start a new recording")
        }

        ToolbarItem(placement: .automatic) {
            Picker("Sort", selection: $sortOption) {
                ForEach(LibrarySortOption.allCases) { option in
                    Text(option.rawValue).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .help("Sort recordings")
        }
    }

    // MARK: - Context Menu

    @ViewBuilder
    private func videoContextMenu(for video: Video) -> some View {
        Button {
            renameVideo(video)
        } label: {
            Label("Rename", systemImage: "pencil")
        }

        if let link = video.driveShareLink, !link.isEmpty {
            Button {
                copyShareLink(link)
            } label: {
                Label("Copy Share Link", systemImage: "link")
            }
        }

        Divider()

        Button {
            revealInFinder(video)
        } label: {
            Label("Reveal in Finder", systemImage: "folder")
        }

        Divider()

        Button(role: .destructive) {
            deleteVideo(video)
        } label: {
            Label("Delete", systemImage: "trash")
        }
    }

    // MARK: - Actions

    private func renameVideo(_ video: Video) {
        // Renaming is handled inline in VideoDetailView.
        selectedVideo = video
    }

    private func copyShareLink(_ link: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(link, forType: .string)
    }

    private func revealInFinder(_ video: Video) {
        let url = URL(fileURLWithPath: video.filePath)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    private func deleteVideo(_ video: Video) {
        if selectedVideo?.id == video.id {
            selectedVideo = nil
        }
        // Remove the file from disk.
        let url = URL(fileURLWithPath: video.filePath)
        try? FileManager.default.removeItem(at: url)
        // Remove thumbnail if present.
        if let thumbPath = video.thumbnailPath {
            try? FileManager.default.removeItem(at: URL(fileURLWithPath: thumbPath))
        }
        modelContext.delete(video)
    }
}

// MARK: - Preview

#Preview {
    LibraryView()
        .environment(AppState())
        .modelContainer(for: Video.self, inMemory: true)
}
