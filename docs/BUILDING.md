# Building ClipDrop

## Requirements

| Tool | Minimum Version | Notes |
|------|----------------|-------|
| macOS | 14.0 (Sonoma) | Required for ScreenCaptureKit APIs used by ClipDrop |
| Xcode | 15.0 | Swift 5.9+, SwiftData, Observation framework |
| Swift | 5.9 | Ships with Xcode 15 |
| Git | 2.0+ | For cloning the repository |

### Optional

| Tool | Purpose |
|------|---------|
| [Homebrew](https://brew.sh) | Install optional dependencies |
| [create-dmg](https://github.com/create-dmg/create-dmg) | Build `.dmg` distribution (`brew install create-dmg`) |
| [xcpretty](https://github.com/xcpretty/xcpretty) | Prettier xcodebuild output (`gem install xcpretty`) |
| FFmpeg | Faster thumbnail generation (`brew install ffmpeg`) |

---

## Quick Start

```bash
# Clone the repository
git clone https://github.com/jamesmclean/Loon.git
cd Loon

# Open in Xcode
open ClipDrop/ClipDrop.xcodeproj
```

In Xcode:

1. Select the **ClipDrop** scheme.
2. Set the run destination to **My Mac**.
3. Press **Cmd+R** to build and run.

---

## Command-Line Build

```bash
# Debug build
xcodebuild -project ClipDrop/ClipDrop.xcodeproj \
    -scheme ClipDrop \
    -configuration Debug \
    -destination "platform=macOS" \
    build

# Release build
xcodebuild -project ClipDrop/ClipDrop.xcodeproj \
    -scheme ClipDrop \
    -configuration Release \
    -destination "platform=macOS" \
    build
```

## Running Tests

```bash
# Unit tests
xcodebuild test \
    -project ClipDrop/ClipDrop.xcodeproj \
    -scheme ClipDrop \
    -destination "platform=macOS" \
    -only-testing:ClipDropTests

# UI tests
xcodebuild test \
    -project ClipDrop/ClipDrop.xcodeproj \
    -scheme ClipDrop \
    -destination "platform=macOS" \
    -only-testing:ClipDropUITests
```

---

## Project Structure

```
Loon/
  ClipDrop/
    ClipDrop/                  # Main app target
      App/                     # App entry point, delegate, state
      Models/                  # SwiftData models (Video, VideoViewEvent, AppSettings)
      Features/
        Recording/             # RecordingEngine, ScreenCaptureManager, CameraCaptureManager
      Services/                # StorageService, ExportService, ThumbnailService, etc.
    ClipDropTests/             # Unit tests
    ClipDropUITests/           # UI tests
  Scripts/                     # Build and release scripts
  docs/                        # Documentation
  .github/                     # CI/CD workflows and templates
```

---

## Code Signing

### Development

Xcode automatically manages signing for debug builds. Select your personal team in **Signing & Capabilities**.

### Distribution

Release builds require a **Developer ID Application** certificate. Set the identity via:

- Xcode: **Signing & Capabilities** > **Signing Certificate** > **Developer ID Application**
- Command line: `CODE_SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)"`

---

## Entitlements

ClipDrop requires the following entitlements:

| Entitlement | Reason |
|------------|--------|
| `com.apple.security.app-sandbox` | App Store and notarization requirement |
| `com.apple.security.device.camera` | Camera access for recording |
| `com.apple.security.device.audio-input` | Microphone access |
| `com.apple.security.files.user-selected.read-write` | Custom storage location |
| `com.apple.security.network.client` | Google Drive uploads |

---

## Google Drive Integration (Optional)

To enable Google Drive uploads during development, see [GOOGLE_DRIVE_SETUP.md](GOOGLE_DRIVE_SETUP.md).

If the credentials file is not present, ClipDrop builds and runs normally -- the Google Drive feature is simply hidden in the UI.

---

## Building the .dmg

```bash
# Requires: create-dmg, valid Developer ID certificate
./Scripts/create-dmg.sh

# The .dmg is written to build/ClipDrop.dmg
```

## Notarizing

```bash
# Store credentials once
xcrun notarytool store-credentials "ClipDrop-Notarize" \
    --apple-id you@example.com \
    --team-id XXXXXXXXXX

# Notarize
./Scripts/notarize.sh build/ClipDrop.dmg --keychain-profile "ClipDrop-Notarize"
```

---

## Troubleshooting

| Problem | Solution |
|---------|----------|
| "Screen Recording" permission not granted | Go to System Settings > Privacy & Security > Screen Recording and enable ClipDrop. You may need to restart the app. |
| Camera/mic permission denied | Grant permissions in System Settings > Privacy & Security > Camera / Microphone. |
| Build fails with missing module | Ensure you are using Xcode 15+ and building for macOS 14+. |
| SwiftData migration error | Delete `~/Library/Application Support/ClipDrop/` and rebuild. This resets local data. |
| `create-dmg` not found | Install with `brew install create-dmg`. |
