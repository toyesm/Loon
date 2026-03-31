# Recording Engine Deep Dive

This document covers the internals of ClipDrop's capture pipeline -- from user intent through to a finished `.mp4` on disk.

## Overview

`RecordingEngine` is the central coordinator. It is an `@Observable` class whose `state` property drives the entire UI. The engine owns four sub-systems:

| Component | Role |
|-----------|------|
| `ScreenCaptureManager` | Wraps ScreenCaptureKit to capture a display at retina resolution, 30 fps, with system audio. |
| `CameraCaptureManager` | Wraps AVCaptureSession for the front-facing camera and microphone. |
| `StreamCompositor` | Composites camera frames as a PiP overlay onto screen frames using Core Image. |
| `VideoWriter` | Thin wrapper around `AVAssetWriter` / `AVAssetWriterInput` that accepts pixel buffers and audio sample buffers. |

---

## State Machine

```
               startRecording()
  ┌─────┐  ──────────────────►  ┌───────────┐
  │ idle │                      │ preparing  │
  └─────┘  ◄── error ────────  └─────┬─────┘
      ▲                               │
      │                          countdown
      │                               │
      │                        ┌──────▼──────┐
      │                        │ countdown(N)│ ── N>1 → countdown(N-1)
      │                        └──────┬──────┘
      │                               │ N=0
      │                        ┌──────▼──────┐
      │    pauseRecording() ──►│  recording   │◄── resumeRecording()
      │                        └──┬───────┬──┘
      │                           │       │
      │                    pause  │       │ stop
      │                           ▼       ▼
      │                     ┌────────┐ ┌─────────┐
      │                     │ paused │ │ stopping │
      │                     └────────┘ └────┬────┘
      │                                     │
      │                              ┌──────▼──────┐
      └────── reset ────────────────│  finished(URL)│
                                     └──────────────┘
```

### Valid Transitions

| From | To | Trigger |
|------|----|---------|
| `idle` | `preparing` | `startRecording()` |
| `preparing` | `countdown(N)` | Pipeline ready, countdown enabled |
| `preparing` | `recording` | Pipeline ready, countdown disabled |
| `preparing` | `idle` | Error during setup |
| `countdown(N)` | `countdown(N-1)` | 1-second timer tick |
| `countdown(1)` | `recording` | Countdown complete |
| `recording` | `paused` | `pauseRecording()` |
| `paused` | `recording` | `resumeRecording()` |
| `recording` | `stopping` | `stopRecording()` |
| `paused` | `stopping` | `stopRecording()` |
| `stopping` | `finished(URL)` | Writer finalized |
| `stopping` | `idle` | Writer failed / no output |

Guard clauses prevent invalid transitions (e.g., calling `pauseRecording()` while idle is a no-op).

---

## Capture Pipeline

### Screen Capture (ScreenCaptureKit)

1. `SCShareableContent.excludingDesktopWindows(_:onScreenWindowsOnly:)` fetches available displays and windows.
2. An `SCContentFilter` is created for the target display, excluding the ClipDrop app itself.
3. `SCStreamConfiguration` is set to:
   - **Resolution:** display width/height multiplied by 2 (Retina).
   - **Frame rate:** 30 fps (`minimumFrameInterval` = 1/30).
   - **Pixel format:** `kCVPixelFormatType_32BGRA`.
   - **Cursor:** visible (`showsCursor = true`).
   - **Audio:** system audio at 48 kHz stereo.
4. A `StreamOutputHandler` (conforming to `SCStreamOutput`) dispatches incoming sample buffers to the engine's `handleScreenFrame` and `handleAudioBuffer` callbacks on `DispatchQueue.global(qos: .userInteractive)`.

### Camera Capture (AVCaptureSession)

1. The session preset is `.hd1280x720`.
2. Inputs: default video device + default audio device.
3. Outputs: `AVCaptureVideoDataOutput` (BGRA, discards late frames) and `AVCaptureAudioDataOutput`, each with a dedicated serial dispatch queue.
4. A `CaptureOutputDelegate` forwards buffers to the engine's `handleCameraFrame` and `handleAudioBuffer` callbacks.

### Compositing

When the recording mode is `screenAndCamera`, every screen frame triggers compositing:

1. The engine keeps a reference to the **latest** camera sample buffer (`latestCameraBuffer`).
2. `StreamCompositor.composite(screenBuffer:cameraBuffer:outputSize:)` uses Core Image to:
   - Convert both buffers to `CIImage`.
   - Scale and position the camera image as a circular PiP overlay (bottom-right corner).
   - Render the composited image into a `CVPixelBuffer`.
3. The resulting pixel buffer is written via `VideoWriter.appendVideoPixelBuffer(_:presentationTime:)`.
4. If compositing fails (e.g., no camera buffer yet), the raw screen frame is written as a fallback.

### Video Writing

`VideoWriter` wraps `AVAssetWriter` configured for `.mp4`:

- **Video input:** H.264 (or HEVC based on `AppSettings.defaultVideoFormat`) with the output dimensions from the engine.
- **Audio input:** AAC at 48 kHz stereo, 128 kbps.
- **Pixel buffer adaptor:** Allows direct `CVPixelBuffer` appending for composited frames.
- `finish()` is `async` -- it waits for `AVAssetWriter.finishWriting()` to complete before the engine transitions to `.finished`.

---

## Elapsed Time Tracking

A `Timer` fires every 0.1 seconds while in the `.recording` state:

```
elapsedTime = now - recordingStartDate - pausedAccumulated
```

- `recordingStartDate` is captured once when the state enters `.recording`.
- `pausedAccumulated` accumulates the total time spent in `.paused` states.
- The timer is invalidated on pause and stop, and restarted on resume.

This approach avoids drift from Timer scheduling jitter because it always computes from wall-clock anchors.

---

## Recording Modes

### Screen & Camera (`screenAndCamera`)

Both capture managers run simultaneously. Screen frames are composited with camera frames before writing.

### Screen Only (`screenOnly`)

Only `ScreenCaptureManager` is started. Screen frames are written directly. System audio is captured.

### Camera Only (`cameraOnly`)

Only `CameraCaptureManager` is started. Output dimensions are 1280x720. Microphone audio is captured.

---

## Output Format

| Property | Value |
|----------|-------|
| Container | `.mp4` |
| Video codec | H.264 (default) or HEVC |
| Audio codec | AAC |
| Audio sample rate | 48,000 Hz |
| Audio channels | 2 (stereo) |
| Frame rate | 30 fps |
| Pixel format | BGRA (capture) -> H.264/HEVC (encoded) |

---

## Error Handling

- **Permission denied:** ScreenCaptureKit requires the user to grant Screen Recording permission in System Settings. If denied, `SCShareableContent` throws and the engine resets to `.idle`.
- **No camera:** If no video device is available, `CameraCaptureManager.startCapture()` throws. In `screenAndCamera` mode this is caught and the engine could fall back to `screenOnly` (planned).
- **Writer failure:** If `AVAssetWriter` enters a failed state, `finish()` resolves and the engine transitions to `.idle` instead of `.finished`.
- **Disk full:** The writer will fail to append buffers; the engine logs the error and stops gracefully.

---

## Performance Considerations

- **Zero-copy where possible.** Screen frames from ScreenCaptureKit arrive as IOSurface-backed `CMSampleBuffer`s. When no compositing is needed (`screenOnly`), they are passed directly to the writer.
- **Lock-free camera buffer sharing.** `latestCameraBuffer` is a simple reference swap; the camera queue writes it and the screen queue reads it. Tearing is acceptable because a stale camera frame is visually indistinguishable at 30 fps.
- **Retina resolution.** The default capture size is 2x the logical display resolution. This produces crisp output but generates large files. The quality setting in `AppSettings` will eventually control the capture scale factor.
- **Late frame discard.** `AVCaptureVideoDataOutput.alwaysDiscardsLateVideoFrames` is enabled on the camera to prevent buffer backpressure.
