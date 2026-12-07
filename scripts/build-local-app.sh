#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="SwishPro"
DIST_DIR="$ROOT_DIR/dist"
APP_DIR="$DIST_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
RAW_DIR="$DIST_DIR/raw"
SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk"

ARCH="$(uname -m)"
if [[ "$ARCH" == "arm64" ]]; then
  TARGET_TRIPLE="arm64-apple-macos13.0"
elif [[ "$ARCH" == "x86_64" ]]; then
  TARGET_TRIPLE="x86_64-apple-macos13.0"
else
  echo "Unsupported architecture: $ARCH"
  exit 1
fi

echo "Building $APP_NAME binary for $ARCH..."
cd "$ROOT_DIR"
mkdir -p "$RAW_DIR"
/usr/bin/swiftc -parse-as-library Sources/*.swift \
  -sdk "$SDK_PATH" \
  -target "$TARGET_TRIPLE" \
  -framework SwiftUI \
  -framework AppKit \
  -framework CoreText \
  -framework AVFoundation \
  -framework CoreImage \
  -framework CoreVideo \
  -framework WebKit \
  -framework ServiceManagement \
  -framework UniformTypeIdentifiers \
  -o "$RAW_DIR/$APP_NAME"

echo "Creating app bundle..."
rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$RAW_DIR/$APP_NAME" "$MACOS_DIR/$APP_NAME"
cp "$ROOT_DIR/packaging/Info.plist" "$CONTENTS_DIR/Info.plist"
if [[ -d "$ROOT_DIR/Resources" ]]; then
  cp -R "$ROOT_DIR/Resources/." "$RESOURCES_DIR/"
fi
chmod +x "$MACOS_DIR/$APP_NAME"

xattr -c "$APP_DIR" "$CONTENTS_DIR" "$CONTENTS_DIR/Info.plist" "$MACOS_DIR/$APP_NAME" || true
codesign --force --deep --sign - "$APP_DIR"

echo ""
echo "Done: $APP_DIR"
echo "Open with: open \"$APP_DIR\""
