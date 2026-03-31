#!/bin/bash
#
# create-dmg.sh — Build a signed .dmg distribution for ClipDrop
#
# Prerequisites:
#   - Xcode command-line tools installed
#   - create-dmg (https://github.com/create-dmg/create-dmg) installed via Homebrew
#   - Valid "Developer ID Application" certificate in the keychain
#
# Usage:
#   ./Scripts/create-dmg.sh [--identity "Developer ID Application: ..."]
#
# Environment variables:
#   CLIPDROP_SCHEME        Xcode scheme name          (default: ClipDrop)
#   CLIPDROP_PROJECT       Xcode project path         (default: ClipDrop/ClipDrop.xcodeproj)
#   CLIPDROP_CONFIGURATION Build configuration        (default: Release)
#   CODE_SIGN_IDENTITY     Signing identity            (default: "Developer ID Application")
#   DMG_BACKGROUND         Path to .png background     (optional)

set -euo pipefail

# ─── Configuration ───────────────────────────────────────────────────────────

SCHEME="${CLIPDROP_SCHEME:-ClipDrop}"
PROJECT="${CLIPDROP_PROJECT:-ClipDrop/ClipDrop.xcodeproj}"
CONFIGURATION="${CLIPDROP_CONFIGURATION:-Release}"
IDENTITY="${CODE_SIGN_IDENTITY:-Developer ID Application}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
ARCHIVE_PATH="$BUILD_DIR/$SCHEME.xcarchive"
EXPORT_DIR="$BUILD_DIR/export"
APP_PATH="$EXPORT_DIR/$SCHEME.app"
DMG_OUTPUT="$BUILD_DIR/$SCHEME.dmg"
DMG_BACKGROUND="${DMG_BACKGROUND:-}"

# Parse optional arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        --identity)
            IDENTITY="$2"
            shift 2
            ;;
        *)
            echo "Unknown argument: $1" >&2
            exit 1
            ;;
    esac
done

# ─── Helpers ─────────────────────────────────────────────────────────────────

log() { echo "==> $*"; }
fail() { echo "ERROR: $*" >&2; exit 1; }

require_tool() {
    command -v "$1" >/dev/null 2>&1 || fail "'$1' is required but not found in PATH."
}

# ─── Preflight Checks ───────────────────────────────────────────────────────

require_tool xcodebuild
require_tool create-dmg
require_tool codesign

log "Cleaning build directory..."
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

# ─── Step 1: Archive ────────────────────────────────────────────────────────

log "Archiving $SCHEME ($CONFIGURATION)..."
xcodebuild archive \
    -project "$ROOT_DIR/$PROJECT" \
    -scheme "$SCHEME" \
    -configuration "$CONFIGURATION" \
    -archivePath "$ARCHIVE_PATH" \
    -destination "generic/platform=macOS" \
    CODE_SIGN_IDENTITY="$IDENTITY" \
    DEVELOPMENT_TEAM="" \
    | xcpretty || true

[ -d "$ARCHIVE_PATH" ] || fail "Archive not found at $ARCHIVE_PATH"
log "Archive created."

# ─── Step 2: Export .app from Archive ────────────────────────────────────────

log "Exporting .app from archive..."

EXPORT_OPTIONS_PLIST="$BUILD_DIR/ExportOptions.plist"
cat > "$EXPORT_OPTIONS_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>developer-id</string>
    <key>signingStyle</key>
    <string>automatic</string>
</dict>
</plist>
PLIST

xcodebuild -exportArchive \
    -archivePath "$ARCHIVE_PATH" \
    -exportPath "$EXPORT_DIR" \
    -exportOptionsPlist "$EXPORT_OPTIONS_PLIST" \
    | xcpretty || true

[ -d "$APP_PATH" ] || fail ".app not found at $APP_PATH"
log "Exported $APP_PATH"

# ─── Step 3: Verify Code Signature ──────────────────────────────────────────

log "Verifying code signature..."
codesign --verify --deep --strict "$APP_PATH"
log "Code signature valid."

# ─── Step 4: Build .dmg ─────────────────────────────────────────────────────

log "Building .dmg..."

DMG_ARGS=(
    --volname "$SCHEME"
    --volicon "$APP_PATH/Contents/Resources/AppIcon.icns"
    --window-pos 200 120
    --window-size 660 400
    --icon-size 80
    --icon "$SCHEME.app" 180 170
    --hide-extension "$SCHEME.app"
    --app-drop-link 480 170
    --no-internet-enable
)

if [ -n "$DMG_BACKGROUND" ] && [ -f "$DMG_BACKGROUND" ]; then
    DMG_ARGS+=(--background "$DMG_BACKGROUND")
fi

create-dmg "${DMG_ARGS[@]}" "$DMG_OUTPUT" "$EXPORT_DIR"

[ -f "$DMG_OUTPUT" ] || fail ".dmg not found at $DMG_OUTPUT"

# ─── Step 5: Sign the .dmg ──────────────────────────────────────────────────

log "Signing .dmg with identity: $IDENTITY"
codesign --force --sign "$IDENTITY" "$DMG_OUTPUT"
codesign --verify "$DMG_OUTPUT"
log ".dmg signed successfully."

# ─── Done ────────────────────────────────────────────────────────────────────

DMG_SIZE=$(du -h "$DMG_OUTPUT" | cut -f1)
log "Build complete: $DMG_OUTPUT ($DMG_SIZE)"
