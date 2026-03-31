import SwiftUI
import ScreenCaptureKit
import AVFoundation

// MARK: - Quality Preset

/// Resolution presets for recording quality selection.
enum QualityPreset: String, CaseIterable, Identifiable {
    case hd720p = "720p"
    case hd1080p = "1080p"
    case uhd4K = "4K"

    var id: String { rawValue }

    var displayName: String { rawValue }

    var resolution: (width: Int, height: Int) {
        switch self {
        case .hd720p: return (1280, 720)
        case .hd1080p: return (1920, 1080)
        case .uhd4K: return (3840, 2160)
        }
    }
}

// MARK: - Recording Setup View

/// SwiftUI modal for configuring a new recording session. Lets the user choose
/// the recording mode (Screen+Cam, Screen Only, Camera Only), pick a display,
/// camera, microphone, and quality preset before starting.
struct RecordingSetupView: View {

    // MARK: - Environment

    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    // MARK: - State

    @State private var selectedMode: RecordingMode = .screenAndCamera
    @State private var availableDisplays: [SCDisplay] = []
    @State private var selectedDisplay: SCDisplay?
    @State private var availableCameras: [AVCaptureDevice] = []
    @State private var selectedCamera: AVCaptureDevice?
    @State private var availableMicrophones: [AVCaptureDevice] = []
    @State private var selectedMicrophone: AVCaptureDevice?
    @State private var selectedQuality: QualityPreset = .hd1080p
    @State private var isLoading = true

    // MARK: - Body

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.lg) {
            // Header
            headerSection

            // Mode selector
            modeSelector

            Divider()

            // Device pickers
            devicePickers

            Divider()

            // Quality
            qualitySelector

            Spacer()

            // Start button
            startButton
        }
        .padding(DesignTokens.Spacing.lg)
        .frame(width: 480, minHeight: 520)
        .task {
            await loadAvailableDevices()
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            Image(systemName: "record.circle")
                .font(.system(size: 36))
                .foregroundStyle(DesignTokens.Colors.destructive)

            Text("New Recording")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Choose your recording mode and devices")
                .font(.subheadline)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
        }
    }

    // MARK: - Mode Selector

    private var modeSelector: some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            modeCard(
                mode: .screenAndCamera,
                title: "Screen + Cam",
                icon: "rectangle.inset.filled.and.person.filled",
                description: "Record screen with camera overlay"
            )
            modeCard(
                mode: .screenOnly,
                title: "Screen Only",
                icon: "rectangle.dashed",
                description: "Record screen without camera"
            )
            modeCard(
                mode: .cameraOnly,
                title: "Camera Only",
                icon: "person.crop.rectangle",
                description: "Record camera and microphone"
            )
        }
    }

    private func modeCard(mode: RecordingMode, title: String, icon: String, description: String) -> some View {
        let isSelected = selectedMode == mode

        return Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                selectedMode = mode
            }
        } label: {
            VStack(spacing: DesignTokens.Spacing.sm) {
                Image(systemName: icon)
                    .font(.system(size: 24))
                    .frame(height: 28)

                Text(title)
                    .font(.caption)
                    .fontWeight(.medium)

                Text(description)
                    .font(.caption2)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, DesignTokens.Spacing.sm)
            .padding(.horizontal, DesignTokens.Spacing.xs)
            .background(
                RoundedRectangle(cornerRadius: DesignTokens.Radii.md)
                    .fill(isSelected ? DesignTokens.Colors.primary.opacity(0.1) : Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.Radii.md)
                    .strokeBorder(isSelected ? DesignTokens.Colors.primary : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Device Pickers

    private var devicePickers: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            // Display picker (shown for screen modes).
            if selectedMode != .cameraOnly {
                pickerRow(label: "Display", icon: "display") {
                    Picker("Display", selection: $selectedDisplay) {
                        ForEach(availableDisplays, id: \.displayID) { display in
                            Text("Display \(display.displayID) (\(display.width)x\(display.height))")
                                .tag(Optional(display))
                        }
                    }
                    .labelsHidden()
                }
            }

            // Camera picker (shown for camera modes).
            if selectedMode != .screenOnly {
                pickerRow(label: "Camera", icon: "camera") {
                    Picker("Camera", selection: $selectedCamera) {
                        Text("None").tag(AVCaptureDevice?.none)
                        ForEach(availableCameras, id: \.uniqueID) { camera in
                            Text(camera.localizedName).tag(Optional(camera))
                        }
                    }
                    .labelsHidden()
                }
            }

            // Microphone picker.
            pickerRow(label: "Microphone", icon: "mic") {
                Picker("Microphone", selection: $selectedMicrophone) {
                    Text("None").tag(AVCaptureDevice?.none)
                    ForEach(availableMicrophones, id: \.uniqueID) { mic in
                        Text(mic.localizedName).tag(Optional(mic))
                    }
                }
                .labelsHidden()
            }
        }
    }

    private func pickerRow<Content: View>(label: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Label(label, systemImage: icon)
                .font(.subheadline)
                .frame(width: 110, alignment: .leading)

            content()
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Quality Selector

    private var qualitySelector: some View {
        HStack {
            Label("Quality", systemImage: "slider.horizontal.3")
                .font(.subheadline)
                .frame(width: 110, alignment: .leading)

            Picker("Quality", selection: $selectedQuality) {
                ForEach(QualityPreset.allCases) { preset in
                    Text(preset.displayName).tag(preset)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    // MARK: - Start Button

    private var startButton: some View {
        Button {
            startRecording()
        } label: {
            HStack(spacing: DesignTokens.Spacing.sm) {
                Image(systemName: "record.circle.fill")
                Text("Start Recording")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, DesignTokens.Spacing.sm)
        }
        .buttonStyle(.borderedProminent)
        .tint(DesignTokens.Colors.destructive)
        .controlSize(.large)
        .disabled(isLoading)
    }

    // MARK: - Actions

    private func loadAvailableDevices() async {
        // Load displays from ScreenCaptureKit.
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            availableDisplays = content.displays
            if selectedDisplay == nil {
                selectedDisplay = content.displays.first
            }
        } catch {
            // Displays will remain empty; the picker will show nothing.
        }

        // Load cameras and microphones.
        availableCameras = CameraCaptureManager.availableCameras
        availableMicrophones = CameraCaptureManager.availableMicrophones

        selectedCamera = availableCameras.first
        selectedMicrophone = availableMicrophones.first

        isLoading = false
    }

    private func startRecording() {
        appState.recordingMode = selectedMode
        appState.recordingEngine.startRecording(mode: selectedMode, display: selectedDisplay)
        dismiss()
    }
}

// MARK: - Preview

#Preview {
    RecordingSetupView()
        .environment(AppState())
}
