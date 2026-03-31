import Foundation
import AVFoundation
import os

// MARK: - Camera Capture Manager

/// Manages an AVCaptureSession for camera and microphone input. Outputs 1280x720 BGRA video
/// frames and audio sample buffers through callbacks. Exposes the underlying session for
/// live preview layers.
final class CameraCaptureManager: NSObject, @unchecked Sendable {

    // MARK: Callbacks

    /// Called on a dedicated video queue whenever a new camera frame arrives.
    var onVideoSampleBuffer: ((CMSampleBuffer) -> Void)?

    /// Called on a dedicated audio queue whenever a new microphone sample arrives.
    var onAudioSampleBuffer: ((CMSampleBuffer) -> Void)?

    // MARK: Private Properties

    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.clipdrop", category: "CameraCaptureManager")
    private let captureSession = AVCaptureSession()
    private let videoOutputQueue = DispatchQueue(label: "com.clipdrop.camera.video", qos: .userInteractive)
    private let audioOutputQueue = DispatchQueue(label: "com.clipdrop.camera.audio", qos: .userInteractive)

    private var videoDataOutput: AVCaptureVideoDataOutput?
    private var audioDataOutput: AVCaptureAudioDataOutput?
    private var outputDelegate: CaptureOutputDelegate?

    // MARK: - Public API

    /// Starts the camera and microphone capture session.
    ///
    /// Video output is configured for 1280x720 at BGRA pixel format.
    /// Late video frames are discarded to keep the pipeline responsive.
    ///
    /// - Parameters:
    ///   - camera: The camera device to use. Defaults to the system default video device.
    ///   - microphone: The microphone device to use. Defaults to the system default audio device.
    func startCapture(
        camera: AVCaptureDevice? = nil,
        microphone: AVCaptureDevice? = nil
    ) throws {
        let cameraDevice = camera ?? AVCaptureDevice.default(for: .video)
        let micDevice = microphone ?? AVCaptureDevice.default(for: .audio)

        captureSession.beginConfiguration()
        captureSession.sessionPreset = .hd1280x720

        // Add camera input.
        if let cameraDevice {
            let cameraInput = try AVCaptureDeviceInput(device: cameraDevice)
            if captureSession.canAddInput(cameraInput) {
                captureSession.addInput(cameraInput)
                logger.info("Added camera input: \(cameraDevice.localizedName)")
            } else {
                logger.warning("Cannot add camera input for device: \(cameraDevice.localizedName)")
            }
        } else {
            logger.warning("No camera device available")
        }

        // Add microphone input.
        if let micDevice {
            let micInput = try AVCaptureDeviceInput(device: micDevice)
            if captureSession.canAddInput(micInput) {
                captureSession.addInput(micInput)
                logger.info("Added microphone input: \(micDevice.localizedName)")
            } else {
                logger.warning("Cannot add microphone input for device: \(micDevice.localizedName)")
            }
        } else {
            logger.warning("No microphone device available")
        }

        // Create the delegate that forwards samples to our callbacks.
        let delegate = CaptureOutputDelegate(
            onVideo: { [weak self] sampleBuffer in
                self?.onVideoSampleBuffer?(sampleBuffer)
            },
            onAudio: { [weak self] sampleBuffer in
                self?.onAudioSampleBuffer?(sampleBuffer)
            }
        )
        outputDelegate = delegate

        // Add video data output: BGRA pixel format, discard late frames.
        let videoOutput = AVCaptureVideoDataOutput()
        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(delegate, queue: videoOutputQueue)

        if captureSession.canAddOutput(videoOutput) {
            captureSession.addOutput(videoOutput)
            videoDataOutput = videoOutput
        }

        // Add audio data output.
        let audioOutput = AVCaptureAudioDataOutput()
        audioOutput.setSampleBufferDelegate(delegate, queue: audioOutputQueue)

        if captureSession.canAddOutput(audioOutput) {
            captureSession.addOutput(audioOutput)
            audioDataOutput = audioOutput
        }

        captureSession.commitConfiguration()
        captureSession.startRunning()

        logger.info("Camera capture session started (1280x720 BGRA)")
    }

    /// Stops the capture session and removes all inputs and outputs.
    func stopCapture() {
        captureSession.stopRunning()

        captureSession.beginConfiguration()
        for input in captureSession.inputs {
            captureSession.removeInput(input)
        }
        for output in captureSession.outputs {
            captureSession.removeOutput(output)
        }
        captureSession.commitConfiguration()

        videoDataOutput = nil
        audioDataOutput = nil
        outputDelegate = nil

        logger.info("Camera capture session stopped")
    }

    /// The underlying AVCaptureSession, suitable for connecting to an AVCaptureVideoPreviewLayer.
    var session: AVCaptureSession {
        captureSession
    }

    /// Returns all available cameras on this Mac.
    static var availableCameras: [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .externalUnknown],
            mediaType: .video,
            position: .unspecified
        ).devices
    }

    /// Returns all available microphones on this Mac.
    static var availableMicrophones: [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInMicrophone, .externalUnknown],
            mediaType: .audio,
            position: .unspecified
        ).devices
    }
}

// MARK: - Capture Output Delegate

/// Private delegate that routes AVCaptureOutput sample buffers to video or audio closures
/// depending on the output type.
private final class CaptureOutputDelegate: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureAudioDataOutputSampleBufferDelegate {

    private let onVideo: (CMSampleBuffer) -> Void
    private let onAudio: (CMSampleBuffer) -> Void

    init(onVideo: @escaping (CMSampleBuffer) -> Void, onAudio: @escaping (CMSampleBuffer) -> Void) {
        self.onVideo = onVideo
        self.onAudio = onAudio
        super.init()
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        if output is AVCaptureVideoDataOutput {
            onVideo(sampleBuffer)
        } else if output is AVCaptureAudioDataOutput {
            onAudio(sampleBuffer)
        }
    }
}
