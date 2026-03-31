# ClipDrop

**Open-Source Async Video Recording & Sharing — A Native Loom Alternative**

> Record your screen, camera, or both. Save locally. Share via Google Drive link. No subscriptions, no servers, no data leaving your machine unless you want it to.

## Features

- **Screen Recording** — Capture your entire display or a specific window with system audio via ScreenCaptureKit
- **Camera Recording** — Record from your front camera with microphone via AVFoundation
- **Screen + Camera** — Picture-in-picture composite with a draggable camera bubble
- **Pause & Resume** — Pause mid-recording and pick up where you left off
- **Google Drive Sharing** — Upload to Google Drive, get a shareable link, auto-copied to clipboard
- **Video Library** — Browse, search, and sort all your recordings in a grid dashboard
- **Built-in Player** — Play recordings with speed controls (0.5×–2×) and fullscreen
- **Global Hotkeys** — ⌘⇧R (start), ⌘⇧S (stop), ⌘⇧P (pause/resume)
- **Menu Bar App** — Quick access from the menu bar without opening the main window
- **Local-First** — All recordings stored on your machine. Nothing leaves your disk unless you share it.

## Requirements

- macOS 13.0+ (Ventura)
- Xcode 15.0+
- FFmpeg (optional, for thumbnails): `brew install ffmpeg`

## Building from Source

```bash
git clone https://github.com/toyesm/loon.git
cd loon
open ClipDrop/ClipDrop.xcodeproj
# Build and run (⌘R)
```

## Google Drive Setup (Optional)

See [docs/GOOGLE_DRIVE_SETUP.md](docs/GOOGLE_DRIVE_SETUP.md) for instructions on creating Google Cloud credentials.

## Architecture

ClipDrop is a native macOS application with no server component. See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the full technical architecture.

```
SwiftUI Shell → Recording Engine → Storage Layer → Sharing Layer
```

## Tech Stack

| Layer | Technology |
|-------|-----------|
| Language | Swift 5.9+ |
| UI | SwiftUI (macOS 13+) |
| Screen Capture | ScreenCaptureKit |
| Camera/Mic | AVFoundation |
| Video Encoding | AVAssetWriter (H.264 + AAC) |
| PiP Compositing | Core Image |
| Metadata | SwiftData |
| Cloud Sharing | Google Drive API v3 |

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## License

MIT License. See [LICENSE](LICENSE).
