#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="PhotoCleaner"
CONFIG="${1:-Release}"
DERIVED_DIR="$ROOT_DIR/build/DerivedData"
PAYLOAD_DIR="$ROOT_DIR/build/Payload"
IPA_PATH="$ROOT_DIR/build/${APP_NAME}.ipa"

XCODEBUILD_ARGS=(
    -project "$ROOT_DIR/${APP_NAME}.xcodeproj"
    -scheme "$APP_NAME"
    -configuration "$CONFIG"
    -sdk iphoneos
    -destination "generic/platform=iOS"
    -derivedDataPath "$DERIVED_DIR"
    CODE_SIGNING_ALLOWED=NO
    CODE_SIGNING_REQUIRED=NO
    CODE_SIGN_IDENTITY=""
)

if [[ -n "${MARKETING_VERSION:-}" ]]; then
    XCODEBUILD_ARGS+=("MARKETING_VERSION=${MARKETING_VERSION}")
fi
if [[ -n "${CURRENT_PROJECT_VERSION:-}" ]]; then
    XCODEBUILD_ARGS+=("CURRENT_PROJECT_VERSION=${CURRENT_PROJECT_VERSION}")
fi

echo "==> Building ${APP_NAME} (${CONFIG}, iphoneos arm64)..."
xcodebuild "${XCODEBUILD_ARGS[@]}" build

APP_PATH="$DERIVED_DIR/Build/Products/${CONFIG}-iphoneos/${APP_NAME}.app"
if [[ ! -d "$APP_PATH" ]]; then
    echo "Error: Built .app not found at $APP_PATH" >&2
    exit 1
fi

echo "==> Packaging ${IPA_PATH}..."
rm -rf "$PAYLOAD_DIR" "$IPA_PATH"
mkdir -p "$PAYLOAD_DIR"
ditto --noextattr --norsrc "$APP_PATH" "$PAYLOAD_DIR/${APP_NAME}.app"
rm -rf "$PAYLOAD_DIR/${APP_NAME}.app/_CodeSignature"

(cd "$ROOT_DIR/build" && zip -X -qry "${APP_NAME}.ipa" Payload)
rm -rf "$PAYLOAD_DIR"

echo "==> Done: $IPA_PATH"
ls -lh "$IPA_PATH"
