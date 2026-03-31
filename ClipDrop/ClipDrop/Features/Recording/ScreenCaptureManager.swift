import Foundation
import ScreenCaptureKit
import AVFoundation
import os

// MARK: - Screen Capture Manager

/// Wraps ScreenCaptureKit's SCStream to capture a display at Retina resolution, 30 FPS,
/// with system audio at 48 kHz stereo. Vends raw CMSampleBuffers through callbacks.
final class ScreenCaptureManager: NSObject, @unchecked Sendable {

    // MARK: Callbacks

    /// Called on a high-priority queue whenever a new video frame arrives.
    var onVideoSampleBuffer: ((CMSampleBuffer) -> Void)?

    /// Called on a high-priority queue whenever a new audio sample arrives.
    var onAudioSampleBuffer: ((CMSampleBuffer) -> Void)?

    // MARK: Private Properties

    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.clipdrop", category: "ScreenCaptureManager")
    private var stream: SCStream?
    private var streamOutput: StreamOutputHandler?

    // MARK: - Public API

    /// Fetches the current shareable content (displays, windows, applications).
    func prepare() async throws -> SCShareableContent {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        logger.info("Prepared shareable content: \(content.displays.count) displays, \(content.windows.count) windows, \(content.applications.count) applications")
        return content
    }

    /// Starts screen capture for the specified display.
    ///
    /// The stream is configured at Retina resolution (2x), 30 FPS, BGRA pixel format,
    /// with system audio capture at 48 kHz stereo.
    ///
    /// - Parameters:
    ///   - display: The display to capture.
    ///   - excludingApps: Applications to exclude from the capture (e.g., ClipDrop itself).
    func startCapture(display: SCDisplay, excludingApps: [SCRunningApplication] = []) async throws {
        let filter = SCContentFilter(display: display, excludingApplications: excludingApps, exceptingWindows: [])

        let configuration = SCStreamConfiguration()

        // Video: Retina resolution at 30 FPS.
        configuration.width = display.width * 2
        configuration.height = display.height * 2
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 30)
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        configuration.showsCursor = true
        configuration.queueDepth = 6

        // Audio: system audio at 48 kHz stereo.
        configuration.capturesAudio = true
        configuration.sampleRate = 48000
        configuration.channelCount = 2

        let newStream = SCStream(filter: filter, configuration: configuration, delegate: nil)

        // Create and add the output handler.
        let handler = StreamOutputHandler(
            onVideo: { [weak self] sampleBuffer in
                self?.onVideoSampleBuffer?(sampleBuffer)
            },
            onAudio: { [weak self] sampleBuffer in
                self?.onAudioSampleBuffer?(sampleBuffer)
            }
        )
        streamOutput = handler

        try newStream.addStreamOutput(handler, type: .screen, sampleHandlerQueue: .global(qos: .userInteractive))
        try newStream.addStreamOutput(handler, type: .audio, sampleHandlerQueue: .global(qos: .userInteractive))

        try await newStream.startCapture()
        stream = newStream

        logger.info("Screen capture started for display \(display.displayID) at \(display.width * 2)x\(display.height * 2) @30fps")
    }

    /// Stops the current screen capture session and releases resources.
    func stopCapture() async throws {
        guard let stream else {
            logger.warning("No active stream to stop")
            return
        }
        try await stream.stopCapture()
        self.stream = nil
        streamOutput = nil
        logger.info("Screen capture stopped")
    }
}

// MARK: - Stream Output Handler

/// Private SCStreamOutput delegate that routes video and audio sample buffers to closures.
private final class StreamOutputHandler: NSObject, SCStreamOutput, @unchecked Sendable {

    private let onVideo: (CMSampleBuffer) -> Void
    private let onAudio: (CMSampleBuffer) -> Void

    init(onVideo: @escaping (CMSampleBuffer) -> Void, onAudio: @escaping (CMSampleBuffer) -> Void) {
        self.onVideo = onVideo
        self.onAudio = onAudio
        super.init()
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard sampleBuffer.isValid else { return }

        switch type {
        case .screen:
            onVideo(sampleBuffer)
        case .audio:
            onAudio(sampleBuffer)
        @unknown default:
            break
        }
    }
}
