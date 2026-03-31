import Foundation
import ScreenCaptureKit
import AVFoundation
import CoreImage
import os
import Observation

// MARK: - Recording State

enum RecordingState: Equatable {
    case idle
    case preparing
    case countdown(Int)
    case recording
    case paused
    case stopping
    case finished(URL)

    static func == (lhs: RecordingState, rhs: RecordingState) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle),
             (.preparing, .preparing),
             (.recording, .recording),
             (.paused, .paused),
             (.stopping, .stopping):
            return true
        case let (.countdown(a), .countdown(b)):
            return a == b
        case let (.finished(a), .finished(b)):
            return a == b
        default:
            return false
        }
    }
}

// MARK: - Recording Engine

/// Orchestrates the full recording lifecycle: screen capture, camera capture,
/// compositing, and writing to disk. Supports three modes (screenOnly, cameraOnly,
/// screenAndCamera) with a 3-2-1 countdown, pause/resume, and elapsed time tracking.
@Observable
final class RecordingEngine {

    // MARK: Published State

    /// The current state of the recording pipeline.
    private(set) var state: RecordingState = .idle

    /// Elapsed recording time in seconds (excludes paused intervals).
    private(set) var elapsedTime: TimeInterval = 0

    /// The active recording mode.
    private(set) var currentMode: RecordingMode = .screenAndCamera

    // MARK: Sub-systems

    private let screenCaptureManager = ScreenCaptureManager()
    private let cameraCaptureManager = CameraCaptureManager()
    private let compositor = StreamCompositor()

    private var videoWriter: VideoWriter?

    // MARK: Private Properties

    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.clipdrop", category: "RecordingEngine")
    private var elapsedTimer: Timer?
    private var recordingStartDate: Date?
    private var pausedAccumulated: TimeInterval = 0
    private var pauseStartDate: Date?
    private var shortId: String = ""
    private var outputURL: URL?

    /// Stores the latest camera sample buffer for compositing with screen frames.
    private var latestCameraBuffer: CMSampleBuffer?

    /// The output dimensions for the video writer.
    private var outputWidth: Int = 1920
    private var outputHeight: Int = 1080

    // MARK: - Initialization

    init() {}

    // MARK: - Public API

    /// Starts a recording session.
    ///
    /// Creates the output directory, configures capture pipelines for the chosen mode,
    /// runs a 3-2-1 countdown (if enabled in settings), then begins writing frames.
    ///
    /// - Parameters:
    ///   - mode: The recording mode (screen only, camera only, or screen + camera).
    ///   - display: The display to record. If `nil`, the first available display is used.
    @MainActor
    func startRecording(mode: RecordingMode = .screenAndCamera, display: SCDisplay? = nil) {
        guard state == .idle else {
            logger.warning("Cannot start recording from state: \(String(describing: self.state))")
            return
        }

        currentMode = mode
        state = .preparing

        Task {
            do {
                try await prepareAndStart(mode: mode, display: display)
            } catch {
                logger.error("Failed to start recording: \(error.localizedDescription)")
                state = .idle
            }
        }
    }

    /// Pauses the current recording. Frames received while paused are discarded.
    func pauseRecording() {
        guard state == .recording else { return }
        pauseStartDate = Date()
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        state = .paused
        logger.info("Recording paused")
    }

    /// Resumes a paused recording.
    func resumeRecording() {
        guard state == .paused else { return }
        if let pauseStart = pauseStartDate {
            pausedAccumulated += Date().timeIntervalSince(pauseStart)
        }
        pauseStartDate = nil
        startElapsedTimer()
        state = .recording
        logger.info("Recording resumed")
    }

    /// Stops the current recording, finalises the MP4 file, and transitions to `.finished(url)`.
    ///
    /// - Returns: The output file URL, or `nil` if no recording was in progress.
    @MainActor
    func stopRecording() {
        guard state == .recording || state == .paused else { return }
        state = .stopping

        Task {
            await performStop()
        }
    }

    // MARK: - Private: Setup & Start

    private func prepareAndStart(mode: RecordingMode, display: SCDisplay?) async throws {
        // Generate a short ID and create the recording directory.
        shortId = generateShortId()
        let directory = StorageService.shared.createRecordingDirectory(shortId: shortId)
        let fileURL = directory.appendingPathComponent("\(shortId).mp4")
        outputURL = fileURL

        // Determine output dimensions based on mode.
        if mode == .cameraOnly {
            outputWidth = 1280
            outputHeight = 720
        } else if let display {
            outputWidth = display.width * 2  // Retina
            outputHeight = display.height * 2
        } else {
            if let screen = NSScreen.main {
                let scale = Int(screen.backingScaleFactor)
                outputWidth = Int(screen.frame.width) * scale
                outputHeight = Int(screen.frame.height) * scale
            }
        }

        // Configure screen capture callbacks.
        screenCaptureManager.onVideoSampleBuffer = { [weak self] sampleBuffer in
            self?.handleScreenFrame(sampleBuffer)
        }
        screenCaptureManager.onAudioSampleBuffer = { [weak self] sampleBuffer in
            self?.handleAudioBuffer(sampleBuffer)
        }

        // Configure camera capture callbacks.
        cameraCaptureManager.onVideoSampleBuffer = { [weak self] sampleBuffer in
            self?.handleCameraFrame(sampleBuffer)
        }
        cameraCaptureManager.onAudioSampleBuffer = { [weak self] sampleBuffer in
            // In screenAndCamera mode, prefer system audio from screen capture.
            // Only use mic audio from camera in cameraOnly mode.
            if self?.currentMode == .cameraOnly {
                self?.handleAudioBuffer(sampleBuffer)
            }
        }

        // Start capture sources for the chosen mode.
        switch mode {
        case .screenAndCamera:
            let content = try await screenCaptureManager.prepare()
            let targetDisplay = display ?? content.displays.first
            if let targetDisplay {
                let excludedApps = content.applications.filter { app in
                    app.bundleIdentifier == Bundle.main.bundleIdentifier
                }
                try await screenCaptureManager.startCapture(display: targetDisplay, excludingApps: excludedApps)
            }
            try cameraCaptureManager.startCapture()

        case .screenOnly:
            let content = try await screenCaptureManager.prepare()
            let targetDisplay = display ?? content.displays.first
            if let targetDisplay {
                let excludedApps = content.applications.filter { app in
                    app.bundleIdentifier == Bundle.main.bundleIdentifier
                }
                try await screenCaptureManager.startCapture(display: targetDisplay, excludingApps: excludedApps)
            }

        case .cameraOnly:
            try cameraCaptureManager.startCapture()
        }

        // Create the video writer.
        let writer = try VideoWriter(outputURL: fileURL, width: outputWidth, height: outputHeight)
        videoWriter = writer

        // 3-2-1 countdown (if enabled).
        let settings = AppSettings.shared
        if settings.showCountdown {
            for i in stride(from: settings.countdownDuration, through: 1, by: -1) {
                await MainActor.run { state = .countdown(i) }
                try await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }

        // Begin recording.
        await MainActor.run {
            state = .recording
            recordingStartDate = Date()
            pausedAccumulated = 0
            elapsedTime = 0
            startElapsedTimer()
        }

        logger.info("Recording started: mode=\(mode.rawValue), shortId=\(self.shortId), \(self.outputWidth)x\(self.outputHeight)")
    }

    // MARK: - Private: Stop

    private func performStop() async {
        elapsedTimer?.invalidate()
        elapsedTimer = nil

        // Stop captures.
        switch currentMode {
        case .screenAndCamera:
            try? await screenCaptureManager.stopCapture()
            cameraCaptureManager.stopCapture()
        case .screenOnly:
            try? await screenCaptureManager.stopCapture()
        case .cameraOnly:
            cameraCaptureManager.stopCapture()
        }

        // Finish writing.
        if let writer = videoWriter {
            await writer.finish()
        }

        latestCameraBuffer = nil

        let url = outputURL
        await MainActor.run {
            if let url {
                state = .finished(url)
            } else {
                state = .idle
            }
        }

        logger.info("Recording stopped. Output: \(url?.path ?? "nil")")
    }

    // MARK: - Frame Handlers

    private func handleScreenFrame(_ sampleBuffer: CMSampleBuffer) {
        guard state == .recording else { return }

        switch currentMode {
        case .screenAndCamera:
            handleCompositeFrame(screenBuffer: sampleBuffer, cameraBuffer: latestCameraBuffer)

        case .screenOnly:
            guard let writer = videoWriter else { return }
            writer.appendVideoBuffer(sampleBuffer)

        case .cameraOnly:
            break
        }
    }

    private func handleCameraFrame(_ sampleBuffer: CMSampleBuffer) {
        guard state == .recording else { return }

        // Always keep the latest camera buffer for compositing.
        latestCameraBuffer = sampleBuffer

        if currentMode == .cameraOnly {
            guard let writer = videoWriter else { return }
            writer.appendVideoBuffer(sampleBuffer)
        }
    }

    private func handleCompositeFrame(screenBuffer: CMSampleBuffer, cameraBuffer: CMSampleBuffer?) {
        guard let writer = videoWriter else { return }

        let outputSize = CGSize(width: outputWidth, height: outputHeight)
        if let composited = compositor.composite(
            screenBuffer: screenBuffer,
            cameraBuffer: cameraBuffer,
            outputSize: outputSize
        ) {
            let presentationTime = CMSampleBufferGetPresentationTimeStamp(screenBuffer)
            writer.appendVideoPixelBuffer(composited, presentationTime: presentationTime)
        } else {
            // Fallback: write screen frame directly if compositing fails.
            writer.appendVideoBuffer(screenBuffer)
        }
    }

    private func handleAudioBuffer(_ sampleBuffer: CMSampleBuffer) {
        guard state == .recording else { return }
        videoWriter?.appendAudioBuffer(sampleBuffer)
    }

    // MARK: - Timer

    private func startElapsedTimer() {
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self, let start = self.recordingStartDate else { return }
            self.elapsedTime = Date().timeIntervalSince(start) - self.pausedAccumulated
        }
    }

    // MARK: - Helpers

    private func generateShortId() -> String {
        let chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        return String((0..<8).map { _ in chars.randomElement()! })
    }
}
