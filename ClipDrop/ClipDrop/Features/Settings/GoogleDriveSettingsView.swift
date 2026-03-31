import SwiftUI

struct GoogleDriveSettingsView: View {

    // MARK: - State

    @Environment(AppState.self) private var appState

    @AppStorage("googleDriveEmail") private var accountEmail: String = ""
    @AppStorage("googleDriveStorageUsed") private var storageUsedBytes: Int64 = 0
    @AppStorage("googleDriveAutoUpload") private var autoUpload: Bool = false

    // MARK: - Body

    var body: some View {
        Form {
            connectionSection
            if appState.isGoogleDriveConnected {
                accountSection
                uploadSection
            }
        }
        .formStyle(.grouped)
        .padding(.vertical, DesignTokens.Spacing.sm)
    }

    // MARK: - Connection

    private var connectionSection: some View {
        Section {
            HStack {
                Label {
                    Text(appState.isGoogleDriveConnected ? "Connected" : "Not Connected")
                        .font(DesignTokens.Typography.bodyFont)
                        .foregroundStyle(
                            appState.isGoogleDriveConnected
                                ? DesignTokens.Colors.success
                                : DesignTokens.Colors.textSecondary
                        )
                } icon: {
                    Image(systemName: appState.isGoogleDriveConnected ? "checkmark.circle.fill" : "xmark.circle")
                        .foregroundStyle(
                            appState.isGoogleDriveConnected
                                ? DesignTokens.Colors.success
                                : DesignTokens.Colors.textSecondary
                        )
                }

                Spacer()

                if appState.isGoogleDriveConnected {
                    Button("Disconnect") {
                        disconnect()
                    }
                } else {
                    Button("Connect Google Drive") {
                        connect()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(DesignTokens.Colors.primary)
                }
            }
        } header: {
            Text("Connection")
        }
    }

    // MARK: - Account Details

    private var accountSection: some View {
        Section {
            LabeledContent("Account") {
                Text(accountEmail)
                    .font(DesignTokens.Typography.bodyFont)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
            }

            LabeledContent("Storage Used") {
                Text(ByteCountFormatter.string(fromByteCount: storageUsedBytes, countStyle: .file))
                    .font(DesignTokens.Typography.bodyFont)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
            }
        } header: {
            Text("Account")
        }
    }

    // MARK: - Upload Settings

    private var uploadSection: some View {
        Section {
            Toggle("Auto-upload New Recordings", isOn: $autoUpload)

            LabeledContent("Drive Folder") {
                HStack(spacing: DesignTokens.Spacing.xs) {
                    Image(systemName: "folder.fill")
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                    Text("ClipDrop Recordings")
                        .font(DesignTokens.Typography.bodyFont)
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                }
            }
        } header: {
            Text("Upload")
        } footer: {
            Text("Recordings are uploaded to a \"ClipDrop Recordings\" folder in your Google Drive.")
                .font(DesignTokens.Typography.captionFont)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
        }
    }

    // MARK: - Actions

    private func connect() {
        // TODO: Integrate Google Sign-In OAuth flow.
        // For now, toggle the state to show the connected UI.
        appState.isGoogleDriveConnected = true
    }

    private func disconnect() {
        appState.isGoogleDriveConnected = false
        accountEmail = ""
        storageUsedBytes = 0
        autoUpload = false
    }
}

// MARK: - Preview

#Preview {
    GoogleDriveSettingsView()
        .environment(AppState())
        .frame(width: 480)
}
