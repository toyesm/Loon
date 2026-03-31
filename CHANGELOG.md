# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- Initial project structure and architecture
- Screen recording via ScreenCaptureKit (display/window capture with system audio)
- Camera recording via AVFoundation (front camera + microphone)
- Screen + Camera composite recording with PiP bubble overlay (Core Image)
- Pause and resume during recording
- Global keyboard shortcuts: ⌘⇧R (start), ⌘⇧S (stop), ⌘⇧P (pause/resume)
- Post-recording view with editable title and video preview
- Google Drive integration: upload MP4, set public sharing, copy link to clipboard
- Personal video library with grid view, search, and sort
- Built-in video player with speed controls (0.5×–2×) and fullscreen
- Thumbnail generation (FFmpeg with AVAssetImageGenerator fallback)
- Menu bar icon for quick recording access
- 3-2-1 countdown before recording starts
- Settings: General, Recording, Google Drive, Shortcuts
- SwiftData persistence for video metadata
- Local-first storage in ~/Library/Application Support/ClipDrop/
