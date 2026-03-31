import SwiftUI
import ServiceManagement

struct GeneralSettingsView: View {

    // MARK: - State

    @ObservedObject private var settings = AppSettings.shared
    @AppStorage("showDockIcon") private var showDockIcon: Bool = true

    @State private var diskUsageBytes: Int64 = 0
    @State private var isCalculatingDiskUsage: Bool = false
    @State private var showClearConfirmation: Bool = false

    // MARK: - Body

    var body: some View {
        Form {
            storageLocationSection
            appearanceSection
            diskUsageSection
        }
        .formStyle(.grouped)
        .padding(.vertical, DesignTokens.Spacing.sm)
        .onAppear { refreshDiskUsage() }
    }

    // MARK: - Storage Location

    private var storageLocationSection: some View {
        Section {
            LabeledContent("Storage Location") {
                HStack(spacing: DesignTokens.Spacing.sm) {
                    Text(settings.storageLocation.path)
                        .font(DesignTokens.Typography.captionFont)
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(settings.storageLocation.path)

                    Button("Change\u{2026}") {
                        chooseStorageLocation()
                    }
                }
            }
        } header: {
            Text("Storage")
        }
    }

    // MARK: - Appearance

    private var appearanceSection: some View {
        Section {
            Toggle("Launch at Login", isOn: Binding(
                get: { settings.launchAtLogin },
                set: { newValue in
                    settings.launchAtLogin = newValue
                    updateLaunchAtLogin(newValue)
                }
            ))

            Toggle("Show Dock Icon", isOn: $showDockIcon)
                .onChange(of: showDockIcon) { _, newValue in
                    let policy: NSApplication.ActivationPolicy = newValue ? .regular : .accessory
                    NSApplication.shared.setActivationPolicy(policy)
                }
        } header: {
            Text("Appearance")
        }
    }

    // MARK: - Disk Usage

    private var diskUsageSection: some View {
        Section {
            LabeledContent("Disk Usage") {
                if isCalculatingDiskUsage {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Text(formattedDiskUsage)
                        .font(DesignTokens.Typography.bodyFont)
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                }
            }

            Button("Clear All Recordings", role: .destructive) {
                showClearConfirmation = true
            }
            .confirmationDialog(
                "Clear All Recordings?",
                isPresented: $showClearConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete All Recordings", role: .destructive) {
                    clearAllRecordings()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will permanently delete all local recordings. This action cannot be undone.")
            }
        } header: {
            Text("Data")
        }
    }

    // MARK: - Computed Properties

    private var formattedDiskUsage: String {
        ByteCountFormatter.string(fromByteCount: diskUsageBytes, countStyle: .file)
    }

    // MARK: - Actions

    private func chooseStorageLocation() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "Select"
        panel.message = "Choose a folder to store ClipDrop recordings."

        if panel.runModal() == .OK, let url = panel.url {
            settings.storageLocation = url
            StorageService.shared.setCustomStorageLocation(url.path)
            refreshDiskUsage()
        }
    }

    private func refreshDiskUsage() {
        isCalculatingDiskUsage = true
        Task.detached(priority: .utility) {
            let usage = StorageService.shared.diskUsage()
            await MainActor.run {
                diskUsageBytes = usage
                isCalculatingDiskUsage = false
            }
        }
    }

    private func clearAllRecordings() {
        let storage = StorageService.shared
        let directory = storage.recordingsDirectory
        let fileManager = FileManager.default

        if let contents = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) {
            for item in contents {
                try? fileManager.removeItem(at: item)
            }
        }
        refreshDiskUsage()
    }

    private func updateLaunchAtLogin(_ enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                // Silently handle — the toggle state in AppSettings still reflects intent.
            }
        }
    }
}

// MARK: - Preview

#Preview {
    GeneralSettingsView()
        .frame(width: 480)
}
