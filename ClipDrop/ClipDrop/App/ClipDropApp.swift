import SwiftUI
import SwiftData

@main
struct ClipDropApp: App {

    // MARK: - State

    @State private var appState = AppState()

    @NSApplicationDelegateAdaptor(AppDelegate.self)
    private var appDelegate

    // MARK: - Model Container

    private let modelContainer: ModelContainer = {
        let schema = Schema([Video.self, VideoViewEvent.self])
        let configuration = ModelConfiguration(
            "ClipDrop",
            schema: schema,
            isStoredInMemoryOnly: false
        )
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Failed to create SwiftData ModelContainer: \(error)")
        }
    }()

    // MARK: - Body

    var body: some Scene {

        // Main library window
        WindowGroup("ClipDrop Library", id: "library") {
            LibraryView()
                .environment(appState)
                .environment(appState.recordingEngine)
                .onAppear { appState.isLibraryWindowOpen = true }
                .onDisappear { appState.isLibraryWindowOpen = false }
        }
        .modelContainer(modelContainer)
        .defaultSize(width: 960, height: 640)

        // Menu bar extra
        MenuBarExtra("ClipDrop", systemImage: "record.circle") {
            menuBarContent
        }
        .menuBarExtraStyle(.menu)

        // Settings window
        Settings {
            SettingsView()
                .environment(appState)
                .environment(appState.recordingEngine)
        }
        .modelContainer(modelContainer)
    }

    // MARK: - Menu Bar Content

    @ViewBuilder
    private var menuBarContent: some View {

        if appState.isRecording {
            Button(appState.isPaused ? "Resume Recording" : "Pause Recording") {
                appState.togglePauseResume()
            }
            .keyboardShortcut("P", modifiers: [.command, .shift])

            Button("Stop Recording") {
                appState.stopRecording()
            }
            .keyboardShortcut("S", modifiers: [.command, .shift])
        } else {
            Button("New Recording") {
                appState.showRecordingSetup = true
                appState.startRecording()
            }
            .keyboardShortcut("R", modifiers: [.command, .shift])
        }

        Divider()

        Button("Open Library") {
            openLibraryWindow()
        }
        .keyboardShortcut("L", modifiers: [.command])

        Divider()

        SettingsLink {
            Text("Settings\u{2026}")
        }
        .keyboardShortcut(",", modifiers: [.command])

        Divider()

        Button("Quit ClipDrop") {
            if appState.isRecording {
                appState.stopRecording()
            }
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("Q", modifiers: [.command])
    }

    // MARK: - Helpers

    private func openLibraryWindow() {
        appState.showLibrary = true
        if let window = NSApplication.shared.windows.first(where: {
            $0.identifier?.rawValue.contains("library") == true
        }) {
            window.makeKeyAndOrderFront(nil)
            NSApplication.shared.activate(ignoringOtherApps: true)
        } else {
            // Fall back to URL-based window opening.
            NSWorkspace.shared.open(URL(string: "clipdrop://library")!)
        }
    }
}
