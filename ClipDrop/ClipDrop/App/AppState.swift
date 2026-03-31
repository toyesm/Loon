import SwiftUI
import ScreenCaptureKit
import AVFoundation
import Observation

// MARK: - Recording Mode

enum RecordingMode: String, CaseIterable, Identifiable, Codable {
    case screenOnly
    case screenAndCamera
    case cameraOnly

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .screenOnly:       return "Screen Only"
        case .screenAndCamera:  return "Screen & Camera"
        case .cameraOnly:       return "Camera Only"
        }
    }
}

// MARK: - App State

@Observable
final class AppState {

    // MARK: - Recording State

    var isRecording: Bool = false
    var isPaused: Bool = false
    var currentRecordingId: UUID?
    var recordingMode: RecordingMode = .screenAndCamera

    // MARK: - UI Navigation State

    var showLibrary: Bool = false
    var showSettings: Bool = false
    var showRecordingSetup: Bool = false
    var showPostRecording: Bool = false

    // MARK: - Device Selection

    /// The display to capture. `nil` means the main display.
    var selectedDisplay: SCDisplay?

    /// The camera device to use. `nil` means the system default.
    var selectedCamera: AVCaptureDevice?

    /// The microphone device to use. `nil` means the system default.
    var selectedMicrophone: AVCaptureDevice?

    // MARK: - Sub-systems

    var recordingEngine: RecordingEngine = RecordingEngine()

    // MARK: - Library

    var isLibraryWindowOpen: Bool = false
    var selectedVideoId: UUID?

    // MARK: - Integrations

    var isGoogleDriveConnected: Bool = false

    // MARK: - Actions

    func startRecording() {
        guard !isRecording else { return }
        currentRecordingId = UUID()
        isRecording = true
        isPaused = false
        showRecordingSetup = false
        recordingEngine.startRecording(mode: recordingMode, display: selectedDisplay)
    }

    func stopRecording() {
        guard isRecording else { return }
        recordingEngine.stopRecording()
        isRecording = false
        isPaused = false
        showPostRecording = true
    }

    func togglePauseResume() {
        guard isRecording else { return }
        if isPaused {
            recordingEngine.resumeRecording()
        } else {
            recordingEngine.pauseRecording()
        }
        isPaused.toggle()
    }
}
