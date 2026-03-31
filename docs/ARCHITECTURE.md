# ClipDrop Architecture

This document describes the high-level design of ClipDrop, a local-first screen recorder for macOS with optional Google Drive sharing.

## Design Principles

- **Local-first.** All recordings are stored on disk before any cloud interaction.
- **Privacy by default.** No telemetry, no accounts required, no data leaves the machine unless the user explicitly shares.
- **Minimal resource footprint.** The capture pipeline streams directly to an AVAssetWriter with no intermediate copies.
- **SwiftUI + SwiftData.** Modern Apple frameworks for the UI and persistence layers; no third-party UI dependencies.

---

## Four-Layer Architecture

```
┌──────────────────────────────────────────────┐
│                 Presentation                 │
│  SwiftUI Views  ·  Menu Bar Extra  ·  Overlay│
├──────────────────────────────────────────────┤
│               Application Logic              │
│  AppState  ·  AppSettings  ·  AppDelegate    │
├──────────────────────────────────────────────┤
│                   Services                   │
│  RecordingEngine  ·  StorageService          │
│  ExportService  ·  ThumbnailService          │
│  GoogleDriveService  ·  ShortIDGenerator     │
├──────────────────────────────────────────────┤
│                 Infrastructure               │
│  ScreenCaptureKit  ·  AVFoundation           │
│  SwiftData  ·  FileManager  ·  Google APIs   │
└──────────────────────────────────────────────┘
```

### Layer 1 — Presentation

All user-facing UI is built with SwiftUI. Key surfaces include:

| Surface | Description |
|---------|-------------|
| **Library Window** | Grid of recorded videos with thumbnails, metadata, and playback. |
| **Menu Bar Extra** | Persistent menu bar icon for starting, pausing, and stopping recordings. |
| **Recording Overlay** | Floating countdown and elapsed-time indicator during capture. |
| **Settings Window** | Preferences for storage location, video quality, countdown, keyboard shortcuts, and Google Drive. |

The presentation layer communicates exclusively through `AppState` (an `@Observable` object) and never touches file I/O or capture APIs directly.

### Layer 2 — Application Logic

This layer coordinates user intent with the service layer.

- **`AppState`** — Single source of truth for recording status, selected video, and integration state. Observed by all SwiftUI views.
- **`AppSettings`** — `ObservableObject` backed by `UserDefaults` with registered defaults. Exposes storage location, video quality, countdown preferences, keyboard shortcuts, and launch-at-login.
- **`AppDelegate`** — Registers global keyboard shortcuts via the `KeyboardShortcuts` package. Keeps the app alive when windows are closed (menu bar mode).

### Layer 3 — Services

Stateless (or singleton) services that own the domain logic:

| Service | Responsibility |
|---------|---------------|
| **`RecordingEngine`** | Orchestrates the full capture lifecycle: prepare, countdown, record, pause/resume, stop. Owns the `ScreenCaptureManager`, `CameraCaptureManager`, `StreamCompositor`, and `VideoWriter`. |
| **`StorageService`** | Manages the recordings directory tree under `~/Library/Application Support/ClipDrop/recordings/`. Handles directory creation, deletion, disk-usage calculation, and custom storage locations. |
| **`ExportService`** | Copies recordings to user-chosen locations and extracts file metadata (size, duration, resolution, codec) via `AVURLAsset`. |
| **`ThumbnailService`** | Generates 640x360 JPEG thumbnails using FFmpeg (preferred) with an AVFoundation fallback. |
| **`ShortIDGenerator`** | Produces nanoid-style 8-character IDs from an unambiguous 57-character alphabet. Used as the primary external identifier for recordings. |
| **`GoogleDriveService`** | Handles OAuth 2.0 authentication, file upload (resumable), and share-link creation against the Google Drive v3 API. |

### Layer 4 — Infrastructure

Apple frameworks and external APIs consumed by the service layer:

- **ScreenCaptureKit** — Captures display content at retina resolution with system audio.
- **AVFoundation** — Camera/microphone capture (`AVCaptureSession`) and video writing (`AVAssetWriter`).
- **SwiftData** — Persistent storage for `Video` and `VideoViewEvent` models.
- **FileManager** — Disk operations for the recordings directory tree.
- **Google Drive REST API v3** — Upload and sharing (optional; the app is fully functional offline).

---

## Data Flow

### Recording Lifecycle

```
User taps "Record"
  → AppState.startRecording()
    → RecordingEngine.startRecording(mode:display:)
      → ShortIDGenerator.generate()
      → StorageService.createRecordingDirectory(shortId:)
      → ScreenCaptureManager.startCapture(display:)
      → CameraCaptureManager.startCapture()
      → VideoWriter(outputURL:width:height:)
      → countdown 3…2…1
      → state = .recording
        ← frame callbacks → StreamCompositor → VideoWriter
      → stopRecording()
        → state = .stopping
        → stop captures
        → VideoWriter.finish()
        → ThumbnailService.generateThumbnail()
        → SwiftData insert Video model
        → state = .finished(url)
```

### Recording Modes

| Mode | Screen | Camera | Audio |
|------|--------|--------|-------|
| `screenAndCamera` | ScreenCaptureKit display | AVCaptureSession camera | System audio + mic |
| `screenOnly` | ScreenCaptureKit display | -- | System audio |
| `cameraOnly` | -- | AVCaptureSession camera | Microphone |

In `screenAndCamera` mode the `StreamCompositor` overlays the camera feed as a picture-in-picture circle on the screen capture before writing.

---

## Data Model

### `Video` (SwiftData `@Model`)

| Field | Type | Description |
|-------|------|-------------|
| `id` | `UUID` | Internal primary key |
| `shortId` | `String` | 8-char nanoid, unique, used in file paths and share links |
| `title` | `String` | User-editable title |
| `filePath` | `String` | Absolute path to the `.mp4` file |
| `thumbnailPath` | `String?` | Path to the generated JPEG thumbnail |
| `durationSeconds` | `Double?` | Video duration |
| `resolution` | `String?` | e.g. `"3840x2160"` |
| `fileSize` | `Int64?` | Size in bytes |
| `status` | `RecordingStatus` | `recording`, `processing`, `ready`, `failed` |
| `recordingMode` | `RecordingMode` | The mode used for this recording |
| `driveFileId` | `String?` | Google Drive file ID after upload |
| `driveShareLink` | `String?` | Public share URL |
| `isUploaded` | `Bool` | Whether the recording has been uploaded |
| `viewCount` | `Int` | Local view counter |
| `createdAt` / `updatedAt` | `Date` | Timestamps |
| `views` | `[VideoViewEvent]` | Cascade-deleted view events |

### `VideoViewEvent` (SwiftData `@Model`)

Tracks individual playback events for local analytics.

---

## Directory Layout

```
~/Library/Application Support/ClipDrop/
  recordings/
    <shortId>/
      <shortId>.mp4
      thumbnail.jpg
```

The root directory can be relocated via Settings; `StorageService` transparently handles the custom path.

---

## Threading Model

- **Main actor** — All SwiftUI views and `AppState` mutations.
- **`DispatchQueue.global(qos: .userInteractive)`** — Screen and camera frame callbacks.
- **Dedicated serial queues** — `com.clipdrop.camera.video` and `com.clipdrop.camera.audio` for AVCaptureSession output.
- **Swift concurrency (`async/await`)** — ScreenCaptureKit setup, AVAsset metadata loading, Google Drive network calls.

Frame handlers are designed to be lock-free: the `latestCameraBuffer` reference is written on the camera queue and read on the screen queue. The `StreamCompositor` operates synchronously within the screen-frame callback to avoid additional dispatch overhead.

---

## Dependencies

| Package | Purpose |
|---------|---------|
| [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) | Global hotkey registration and the preferences UI control. |
| [create-dmg](https://github.com/create-dmg/create-dmg) | DMG packaging (build-time only). |

The project deliberately keeps third-party dependencies to a minimum.
