import SwiftUI
import AVFoundation

struct RecordingSettingsView: View {

    // MARK: - State

    @ObservedObject private var settings = AppSettings.shared

    @AppStorage("frameRate") private var frameRate: Int = 30
    @AppStorage("defaultCameraDeviceID") private var defaultCameraDeviceID: String = ""
    @AppStorage("defaultMicrophoneDeviceID") private var defaultMicrophoneDeviceID: String = ""

    @State private var availableCameras: [AVCaptureDevice] = []
    @State private var availableMicrophones: [AVCaptureDevice] = []

    // MARK: - Body

    var body: some View {
        Form {
            modeSection
            qualitySection
            countdownSection
            devicesSection
        }
        .formStyle(.grouped)
        .padding(.vertical, DesignTokens.Spacing.sm)
        .onAppear { refreshDevices() }
    }

    // MARK: - Mode

    private var modeSection: some View {
        Section {
            Picker("Default Mode", selection: Binding(
                get: { settings.defaultRecordingMode },
                set: { settings.defaultRecordingMode = $0 }
            )) {
                Text("Screen & Camera").tag(RecordingMode.screenAndCamera)
                Text("Screen Only").tag(RecordingMode.screenOnly)
                Text("Camera Only").tag(RecordingMode.cameraOnly)
            }
        } header: {
            Text("Recording Mode")
        }
    }

    // MARK: - Quality

    private var qualitySection: some View {
        Section {
            Picker("Video Quality", selection: Binding(
                get: { settings.videoQuality },
                set: { settings.videoQuality = $0 }
            )) {
                Text("Low (720p)").tag(VideoQuality.low)
                Text("Medium (1080p)").tag(VideoQuality.medium)
                Text("High (Native)").tag(VideoQuality.high)
            }

            Picker("Frame Rate", selection: $frameRate) {
                Text("24 FPS").tag(24)
                Text("30 FPS").tag(30)
                Text("60 FPS").tag(60)
            }
        } header: {
            Text("Quality")
        }
    }

    // MARK: - Countdown

    private var countdownSection: some View {
        Section {
            Toggle("Show Countdown", isOn: Binding(
                get: { settings.showCountdown },
                set: { settings.showCountdown = $0 }
            ))

            if settings.showCountdown {
                Stepper(
                    "Countdown: \(settings.countdownDuration)s",
                    value: Binding(
                        get: { settings.countdownDuration },
                        set: { settings.countdownDuration = $0 }
                    ),
                    in: 1...5
                )
            }
        } header: {
            Text("Countdown")
        }
    }

    // MARK: - Devices

    private var devicesSection: some View {
        Section {
            Picker("Camera", selection: $defaultCameraDeviceID) {
                Text("System Default").tag("")
                ForEach(availableCameras, id: \.uniqueID) { device in
                    Text(device.localizedName).tag(device.uniqueID)
                }
            }

            Picker("Microphone", selection: $defaultMicrophoneDeviceID) {
                Text("System Default").tag("")
                ForEach(availableMicrophones, id: \.uniqueID) { device in
                    Text(device.localizedName).tag(device.uniqueID)
                }
            }
        } header: {
            Text("Devices")
        }
    }

    // MARK: - Helpers

    private func refreshDevices() {
        let discoverySession = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .externalUnknown],
            mediaType: .video,
            position: .unspecified
        )
        availableCameras = discoverySession.devices

        let audioSession = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInMicrophone, .externalUnknown],
            mediaType: .audio,
            position: .unspecified
        )
        availableMicrophones = audioSession.devices
    }
}

// MARK: - Preview

#Preview {
    RecordingSettingsView()
        .frame(width: 480)
}
