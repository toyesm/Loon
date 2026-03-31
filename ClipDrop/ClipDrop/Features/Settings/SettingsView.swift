import SwiftUI

struct SettingsView: View {

    // MARK: - Body

    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem {
                    Label("General", systemImage: "gear")
                }

            RecordingSettingsView()
                .tabItem {
                    Label("Recording", systemImage: "record.circle")
                }

            GoogleDriveSettingsView()
                .tabItem {
                    Label("Google Drive", systemImage: "icloud.and.arrow.up")
                }

            ShortcutSettingsView()
                .tabItem {
                    Label("Shortcuts", systemImage: "keyboard")
                }
        }
        .frame(width: 480)
    }
}

// MARK: - Preview

#Preview {
    SettingsView()
        .environment(AppState())
}
