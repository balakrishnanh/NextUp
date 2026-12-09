#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="NextUp"
APP_BUNDLE="/Applications/${APP_NAME}.app"
SKIP_TESTS=false
LAUNCH_AFTER=false

for arg in "$@"; do
  case "$arg" in
    --skip-tests) SKIP_TESTS=true ;;
    --launch) LAUNCH_AFTER=true ;;
    *)
      echo "Unknown option: $arg"
      echo "Usage: ./build.sh [--skip-tests] [--launch]"
      exit 1
      ;;
  esac
done

cd "$ROOT_DIR"

if [[ "$SKIP_TESTS" == false ]]; then
  echo "==> Running unit tests..."
  swift test
fi

echo "==> Building release binary..."
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/${APP_NAME}"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "Error: compiled binary not found at $BIN_PATH"
  exit 1
fi

echo "==> Generating AppIcon.icns..."
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
ICONSET_DIR="${TMP_DIR}/AppIcon.iconset"
swift "${ROOT_DIR}/Scripts/generate_icon.swift" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "${TMP_DIR}/AppIcon.icns"

echo "==> Stopping any running ${APP_NAME} instance..."
pkill -x "$APP_NAME" || true

echo "==> Assembling ${APP_BUNDLE}..."
rm -rf "$APP_BUNDLE"
mkdir -p "${APP_BUNDLE}/Contents/MacOS" "${APP_BUNDLE}/Contents/Resources"
cp "$BIN_PATH" "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"
cp "${ROOT_DIR}/Resources/Info.plist" "${APP_BUNDLE}/Contents/Info.plist"
cp "${TMP_DIR}/AppIcon.icns" "${APP_BUNDLE}/Contents/Resources/AppIcon.icns"
chmod +x "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"

echo "==> Signing ${APP_BUNDLE}..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --verbose "$APP_BUNDLE"

echo "==> Installed ${APP_BUNDLE}"

if [[ "$LAUNCH_AFTER" == true ]]; then
  echo "==> Launching ${APP_NAME}..."
  open "$APP_BUNDLE"
fi
