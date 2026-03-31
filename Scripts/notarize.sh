#!/bin/bash
#
# notarize.sh — Submit a .dmg to Apple's notarization service, wait, and staple
#
# Prerequisites:
#   - Xcode 14+ (xcrun notarytool)
#   - An App Store Connect API key -OR- Apple ID credentials stored in the keychain
#
# Usage (API key — recommended for CI):
#   ./Scripts/notarize.sh build/ClipDrop.dmg \
#       --key ~/.private_keys/AuthKey_XXXXXXXXXX.p8 \
#       --key-id XXXXXXXXXX \
#       --issuer xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
#
# Usage (Apple ID — interactive / keychain profile):
#   ./Scripts/notarize.sh build/ClipDrop.dmg --keychain-profile "ClipDrop-Notarize"
#
# To store credentials once:
#   xcrun notarytool store-credentials "ClipDrop-Notarize" \
#       --apple-id you@example.com --team-id XXXXXXXXXX
#
# Environment variables (override CLI flags):
#   NOTARIZE_KEY            Path to .p8 API key
#   NOTARIZE_KEY_ID         API key ID
#   NOTARIZE_ISSUER         Issuer UUID
#   NOTARIZE_PROFILE        Keychain profile name

set -euo pipefail

# ─── Defaults ────────────────────────────────────────────────────────────────

DMG_PATH=""
API_KEY="${NOTARIZE_KEY:-}"
API_KEY_ID="${NOTARIZE_KEY_ID:-}"
API_ISSUER="${NOTARIZE_ISSUER:-}"
KEYCHAIN_PROFILE="${NOTARIZE_PROFILE:-}"
WAIT_TIMEOUT=3600   # seconds (1 hour)

# ─── Helpers ─────────────────────────────────────────────────────────────────

log()  { echo "==> $*"; }
fail() { echo "ERROR: $*" >&2; exit 1; }

usage() {
    cat <<EOF
Usage: $(basename "$0") <dmg-path> [options]

Options:
  --key <path>               Path to App Store Connect API .p8 key
  --key-id <id>              API key ID
  --issuer <uuid>            Issuer UUID
  --keychain-profile <name>  Keychain profile (created via notarytool store-credentials)
  --timeout <seconds>        Maximum wait time (default: 3600)
  -h, --help                 Show this help message
EOF
    exit 0
}

# ─── Parse Arguments ─────────────────────────────────────────────────────────

while [[ $# -gt 0 ]]; do
    case "$1" in
        --key)              API_KEY="$2"; shift 2 ;;
        --key-id)           API_KEY_ID="$2"; shift 2 ;;
        --issuer)           API_ISSUER="$2"; shift 2 ;;
        --keychain-profile) KEYCHAIN_PROFILE="$2"; shift 2 ;;
        --timeout)          WAIT_TIMEOUT="$2"; shift 2 ;;
        -h|--help)          usage ;;
        -*)                 fail "Unknown option: $1" ;;
        *)
            if [ -z "$DMG_PATH" ]; then
                DMG_PATH="$1"
                shift
            else
                fail "Unexpected argument: $1"
            fi
            ;;
    esac
done

[ -n "$DMG_PATH" ] || fail "No .dmg path provided. Run with --help for usage."
[ -f "$DMG_PATH" ] || fail "File not found: $DMG_PATH"

# ─── Build Auth Flags ────────────────────────────────────────────────────────

AUTH_FLAGS=()

if [ -n "$KEYCHAIN_PROFILE" ]; then
    AUTH_FLAGS+=(--keychain-profile "$KEYCHAIN_PROFILE")
elif [ -n "$API_KEY" ] && [ -n "$API_KEY_ID" ] && [ -n "$API_ISSUER" ]; then
    [ -f "$API_KEY" ] || fail "API key file not found: $API_KEY"
    AUTH_FLAGS+=(--key "$API_KEY" --key-id "$API_KEY_ID" --issuer "$API_ISSUER")
else
    fail "No credentials provided. Supply --keychain-profile OR --key/--key-id/--issuer."
fi

# ─── Preflight ───────────────────────────────────────────────────────────────

command -v xcrun >/dev/null 2>&1 || fail "xcrun not found. Install Xcode command-line tools."
xcrun notarytool --version >/dev/null 2>&1 || fail "notarytool not available. Xcode 14+ required."

# ─── Step 1: Submit ─────────────────────────────────────────────────────────

log "Submitting $(basename "$DMG_PATH") for notarization..."

SUBMIT_OUTPUT=$(xcrun notarytool submit "$DMG_PATH" \
    "${AUTH_FLAGS[@]}" \
    --wait \
    --timeout "$WAIT_TIMEOUT" \
    2>&1)

echo "$SUBMIT_OUTPUT"

# ─── Step 2: Check Result ───────────────────────────────────────────────────

if echo "$SUBMIT_OUTPUT" | grep -q "status: Accepted"; then
    log "Notarization accepted."
elif echo "$SUBMIT_OUTPUT" | grep -q "status: Invalid"; then
    # Extract the submission ID for the log command
    SUBMISSION_ID=$(echo "$SUBMIT_OUTPUT" | grep -oE "id: [a-f0-9-]+" | head -1 | awk '{print $2}')
    if [ -n "$SUBMISSION_ID" ]; then
        log "Fetching notarization log for submission $SUBMISSION_ID..."
        xcrun notarytool log "$SUBMISSION_ID" "${AUTH_FLAGS[@]}" 2>&1 || true
    fi
    fail "Notarization failed with status: Invalid"
else
    # Try to detect timeout or other unexpected status
    if echo "$SUBMIT_OUTPUT" | grep -q "status:"; then
        STATUS=$(echo "$SUBMIT_OUTPUT" | grep "status:" | tail -1)
        fail "Unexpected notarization result: $STATUS"
    fi
    fail "Could not determine notarization status. See output above."
fi

# ─── Step 3: Staple ─────────────────────────────────────────────────────────

log "Stapling notarization ticket to $(basename "$DMG_PATH")..."
xcrun stapler staple "$DMG_PATH"

# ─── Step 4: Verify ─────────────────────────────────────────────────────────

log "Verifying stapled ticket..."
xcrun stapler validate "$DMG_PATH"
spctl --assess --type open --context context:primary-signature "$DMG_PATH" 2>&1 || true

# ─── Done ────────────────────────────────────────────────────────────────────

log "Notarization complete. $(basename "$DMG_PATH") is ready for distribution."
