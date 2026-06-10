#!/bin/bash
# Builds Dictator.app into ./build from the SwiftPM package.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release

APP=build/Dictator.app
BIN=.build/release/Dictator
FRAMEWORK=$(find .build/artifacts -type d -name "macos-arm64_x86_64" -path "*whisper.xcframework*" | head -1)/whisper.framework

if [ ! -d "$FRAMEWORK" ]; then
    echo "error: whisper.framework not found under .build/artifacts" >&2
    exit 1
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Frameworks" "$APP/Contents/Resources"

cp "$BIN" "$APP/Contents/MacOS/Dictator"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp -R "$FRAMEWORK" "$APP/Contents/Frameworks/"

install_name_tool -add_rpath "@executable_path/../Frameworks" "$APP/Contents/MacOS/Dictator" 2>/dev/null || true

# Sign with the stable local "Dictator Dev" identity so macOS keeps the
# Accessibility/Microphone grants across rebuilds; fall back to ad-hoc.
IDENTITY="Dictator Dev"
if ! security find-identity -v -p codesigning | grep -q "$IDENTITY"; then
    IDENTITY="-"
fi

codesign --force --sign "$IDENTITY" "$APP/Contents/Frameworks/whisper.framework"
codesign --force --sign "$IDENTITY" "$APP"

echo "Built $APP"
echo "Run with: open $APP"
