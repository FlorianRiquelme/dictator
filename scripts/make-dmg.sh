#!/bin/bash
# Packages build/Dictator.app into a shippable DMG at build/dist/Dictator-<version>.dmg.
# No Apple Developer account involved: the app keeps its local "Dictator Dev"
# (or ad-hoc) signature, so recipients go through the one-time
# "Open Anyway" flow described in the bundled README.
set -euo pipefail
cd "$(dirname "$0")/.."

./scripts/build-app.sh

APP=build/Dictator.app
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")
OUT=build/dist/Dictator-$VERSION.dmg

STAGE=$(mktemp -d /tmp/dictator-dmg.XXXXXX)
trap 'rm -rf "$STAGE"' EXIT

ditto "$APP" "$STAGE/Dictator.app"
ln -s /Applications "$STAGE/Applications"

cat > "$STAGE/READ ME FIRST.txt" <<'EOF'
Dictator — local dictation for macOS
====================================

What it does: hold a hotkey anywhere, speak, and the transcribed text is
pasted at your cursor. Transcription (whisper.cpp) and text polish (Apple's
on-device foundation model) both run entirely on your Mac's Neural Engine —
never Apple's servers or anyone else's. Your speech and text are never
uploaded. The only network access is the one-time speech-model download.

Requirements
------------
- Apple Silicon Mac, macOS 26 (Tahoe) or later
- ~2 GB free disk space (the speech model downloads on first run)
- Apple Intelligence enabled (System Settings → Apple Intelligence & Siri)
  — optional, only needed for the AI text-polish feature

Install
-------
1. Drag Dictator.app onto the Applications folder in this window.
2. The app isn't notarized by Apple (it's an indie/open-source build),
   so the first launch is blocked:
   - In /Applications, double-click Dictator once and dismiss the warning.
   - Open System Settings → Privacy & Security, scroll down, and click
     "Open Anyway" next to the Dictator message. Confirm.
3. Dictator appears as a crown in the menu bar. The onboarding walks
   you through:
   - granting Microphone + Accessibility permissions
   - downloading the speech model (one-time, ~1.6 GB)
   - picking your hotkey and trying it out

Usage
-----
- Hold the hotkey and speak; release to paste the text where your cursor is.
- Double-tap the hotkey for hands-free mode; tap again to stop.
- Press Esc while recording to cancel.
- If you use the fn/🌐 key as the hotkey, set System Settings → Keyboard →
  "Press 🌐 key to" → "Do Nothing" so it doesn't fight macOS dictation.

Notes
-----
- Memory use is ~1.8 GB while the model is loaded — that's normal.
- All data lives in ~/Library/Application Support/Dictator/ (delete that
  folder plus the app to uninstall completely).
EOF

mkdir -p build/dist
rm -f "$OUT"
hdiutil create -volname "Dictator" -srcfolder "$STAGE" -format UDZO -ov "$OUT"

echo "Packaged $OUT"
