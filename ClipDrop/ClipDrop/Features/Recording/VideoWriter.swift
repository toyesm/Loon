import Foundation
import AVFoundation
import os

// MARK: - Video Writer

/// AVAssetWriter wrapper that encodes H.264 video + AAC audio to an MP4 file.
///
/// Configured for:
/// - Video: H.264 at 2.5 Mbps, 30 FPS expected, High profile
/// - Audio: AAC at 128 kbps, 48 kHz, stereo
///
/// Thread-safe: all buffer appends and state transitions are serialized on an internal queue.
final class VideoWriter {

    // MARK: Properties

    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.clipdrop", category: "VideoWriter")
    private let assetWriter: AVAssetWriter
    private let videoInput: AVAssetWriterInput
    private let audioInput: AVAssetWriterInput
    private let pixelBufferAdaptor: AVAssetWriterInputPixelBufferAdaptor

    private var isStarted = false
    private var isFinished = false
    private let writingQueue = DispatchQueue(label: "com.clipdrop.videowriter", qos: .userInteractive)

    // MARK: - Initialization

    /// Creates a new VideoWriter configured for MP4 output.
    ///
    /// - Parameters:
    ///   - outputURL: The file URL to write the MP4 to. Any existing file at this path is removed.
    ///   - width: The video width in pixels.
    ///   - height: The video height in pixels.
    /// - Throws: If the file cannot be removed or the AVAssetWriter cannot be created.
    init(outputURL: URL, width: Int, height: Int) throws {
        // Remove existing file if present.
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        assetWriter = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)

        // Video input: H.264, 2.5 Mbps, 30 FPS, High profile auto-level.
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 2_500_000,
                AVVideoExpectedSourceFrameRateKey: 30,
                AVVideoMaxKeyFrameIntervalKey: 60,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
            ]
        ]

        videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        videoInput.expectsMediaDataInRealTime = true

        // Pixel buffer adaptor for appending CVPixelBuffers directly (composited frames).
        let sourceAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height
        ]

        pixelBufferAdaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: videoInput,
            sourcePixelBufferAttributes: sourceAttributes
        )

        // Audio input: AAC, 48 kHz stereo, 128 kbps.
        let audioSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 48000,
            AVNumberOfChannelsKey: 2,
            AVEncoderBitRateKey: 128_000
        ]

        audioInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
        audioInput.expectsMediaDataInRealTime = true

        // Add inputs.
        if assetWriter.canAdd(videoInput) {
            assetWriter.add(videoInput)
        } else {
            throw VideoWriterError.cannotAddVideoInput
        }

        if assetWriter.canAdd(audioInput) {
            assetWriter.add(audioInput)
        } else {
            logger.warning("Cannot add audio input to asset writer; recording will have no audio")
        }

        logger.info("VideoWriter initialized: \(width)x\(height) H.264 2.5Mbps + AAC 128kbps @ \(outputURL.lastPathComponent)")
    }

    // MARK: - Public API

    /// Explicitly starts the writing session at the given presentation time.
    ///
    /// Normally this is called automatically on the first appended buffer, but callers
    /// may use this to synchronize the session start with a known timestamp.
    func start(at time: CMTime) {
        writingQueue.sync {
            guard !isStarted, !isFinished else { return }
            assetWriter.startWriting()
            assetWriter.startSession(atSourceTime: time)
            isStarted = true
            logger.info("VideoWriter session started at \(time.seconds)s")
        }
    }

    /// Appends a video sample buffer. Automatically starts the session on the first buffer.
    func appendVideoBuffer(_ sampleBuffer: CMSampleBuffer) {
        writingQueue.async { [weak self] in
            guard let self, !self.isFinished else { return }

            let presentationTime = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)

            if !self.isStarted {
                self.assetWriter.startWriting()
                self.assetWriter.startSession(atSourceTime: presentationTime)
                self.isStarted = true
            }

            guard self.videoInput.isReadyForMoreMediaData else { return }
            if !self.videoInput.append(sampleBuffer) {
                self.logger.warning("Failed to append video sample buffer at \(presentationTime.seconds)s")
            }
        }
    }

    /// Appends a CVPixelBuffer as a video frame at the given presentation time.
    /// Used for composited frames produced by StreamCompositor.
    func appendVideoPixelBuffer(_ pixelBuffer: CVPixelBuffer, presentationTime: CMTime) {
        writingQueue.async { [weak self] in
            guard let self, !self.isFinished else { return }

            if !self.isStarted {
                self.assetWriter.startWriting()
                self.assetWriter.startSession(atSourceTime: presentationTime)
                self.isStarted = true
            }

            guard self.videoInput.isReadyForMoreMediaData else { return }
            if !self.pixelBufferAdaptor.append(pixelBuffer, withPresentationTime: presentationTime) {
                self.logger.warning("Failed to append pixel buffer at \(presentationTime.seconds)s")
            }
        }
    }

    /// Appends an audio sample buffer. Silently drops the buffer if the session has not started.
    func appendAudioBuffer(_ sampleBuffer: CMSampleBuffer) {
        writingQueue.async { [weak self] in
            guard let self, !self.isFinished, self.isStarted else { return }
            guard self.audioInput.isReadyForMoreMediaData else { return }

            if !self.audioInput.append(sampleBuffer) {
                let time = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
                self.logger.warning("Failed to append audio sample buffer at \(time.seconds)s")
            }
        }
    }

    /// Finishes writing, flushes remaining buffers, and closes the MP4 file.
    func finish() async {
        guard !isFinished else { return }
        isFinished = true

        videoInput.markAsFinished()
        audioInput.markAsFinished()

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            assetWriter.finishWriting {
                if self.assetWriter.status == .failed {
                    self.logger.error("VideoWriter failed: \(self.assetWriter.error?.localizedDescription ?? "unknown error")")
                } else {
                    self.logger.info("VideoWriter finished successfully")
                }
                continuation.resume()
            }
        }
    }
}

// MARK: - Errors

enum VideoWriterError: LocalizedError {
    case cannotAddVideoInput
    case cannotAddAudioInput

    var errorDescription: String? {
        switch self {
        case .cannotAddVideoInput:
            return "Cannot add video input to the asset writer."
        case .cannotAddAudioInput:
            return "Cannot add audio input to the asset writer."
        }
    }
}
