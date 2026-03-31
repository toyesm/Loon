import SwiftUI
import KeyboardShortcuts

struct ShortcutSettingsView: View {

    // MARK: - Body

    var body: some View {
        Form {
            shortcutsSection
            resetSection
        }
        .formStyle(.grouped)
        .padding(.vertical, DesignTokens.Spacing.sm)
    }

    // MARK: - Shortcuts

    private var shortcutsSection: some View {
        Section {
            shortcutRow(title: "Start Recording", name: .startRecording)
            shortcutRow(title: "Stop Recording", name: .stopRecording)
            shortcutRow(title: "Pause / Resume", name: .pauseResumeRecording)
        } header: {
            Text("Global Shortcuts")
        } footer: {
            Text("These shortcuts work even when ClipDrop is in the background.")
                .font(DesignTokens.Typography.captionFont)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
        }
    }

    // MARK: - Reset

    private var resetSection: some View {
        Section {
            Button("Reset to Defaults") {
                KeyboardShortcuts.reset(.startRecording)
                KeyboardShortcuts.reset(.stopRecording)
                KeyboardShortcuts.reset(.pauseResumeRecording)
            }
        }
    }

    // MARK: - Helpers

    private func shortcutRow(title: String, name: KeyboardShortcuts.Name) -> some View {
        LabeledContent(title) {
            KeyboardShortcuts.Recorder(for: name)
        }
    }
}

// MARK: - Preview

#Preview {
    ShortcutSettingsView()
        .frame(width: 480)
}
