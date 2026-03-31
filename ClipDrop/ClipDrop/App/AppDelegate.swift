import AppKit
import KeyboardShortcuts

// MARK: - Shortcut Name Definitions

extension KeyboardShortcuts.Name {
    static let startRecording = Self("startRecording", default: .init(.r, modifiers: [.command, .shift]))
    static let stopRecording = Self("stopRecording", default: .init(.s, modifiers: [.command, .shift]))
    static let pauseResumeRecording = Self("pauseResumeRecording", default: .init(.p, modifiers: [.command, .shift]))
}

// MARK: - App Delegate

final class AppDelegate: NSObject, NSApplicationDelegate {

    /// Shared app state injected after launch by the SwiftUI lifecycle.
    /// Set from `ClipDropApp` via the adaptor; used by shortcut callbacks.
    var appState: AppState?

    /// Status bar item for persistent menu bar presence.
    private var statusBarItem: NSStatusItem?

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Run as an accessory (menu bar) app: no Dock icon by default.
        NSApplication.shared.setActivationPolicy(.accessory)

        configureStatusBarItem()
        registerGlobalShortcuts()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep the app running for the menu bar extra even when all windows close.
        return false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            // Re-open the library window when the dock icon is clicked with no windows.
            openLibraryWindow()
        }
        return true
    }

    // MARK: - Status Bar Item

    private func configureStatusBarItem() {
        statusBarItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusBarItem?.button {
            button.image = NSImage(systemSymbolName: "record.circle", accessibilityDescription: "ClipDrop")
            button.toolTip = "ClipDrop"
        }
    }

    /// Updates the status bar icon to reflect the current recording state.
    func updateStatusBarIcon(isRecording: Bool) {
        let symbolName = isRecording ? "record.circle.fill" : "record.circle"
        statusBarItem?.button?.image = NSImage(
            systemSymbolName: symbolName,
            accessibilityDescription: isRecording ? "ClipDrop (Recording)" : "ClipDrop"
        )
        statusBarItem?.button?.contentTintColor = isRecording ? .systemRed : nil
    }

    // MARK: - Global Keyboard Shortcuts

    private func registerGlobalShortcuts() {

        KeyboardShortcuts.onKeyUp(for: .startRecording) { [weak self] in
            guard let appState = self?.appState else { return }
            DispatchQueue.main.async {
                appState.startRecording()
            }
        }

        KeyboardShortcuts.onKeyUp(for: .stopRecording) { [weak self] in
            guard let appState = self?.appState else { return }
            DispatchQueue.main.async {
                appState.stopRecording()
            }
        }

        KeyboardShortcuts.onKeyUp(for: .pauseResumeRecording) { [weak self] in
            guard let appState = self?.appState else { return }
            DispatchQueue.main.async {
                appState.togglePauseResume()
            }
        }
    }

    // MARK: - Helpers

    private func openLibraryWindow() {
        if let window = NSApplication.shared.windows.first(where: {
            $0.identifier?.rawValue.contains("library") == true
        }) {
            window.makeKeyAndOrderFront(nil)
            NSApplication.shared.activate(ignoringOtherApps: true)
        }
    }
}
