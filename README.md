# Dictator

Local-first dictation for macOS — a self-hosted Wispr Flow. Hold a hotkey anywhere, speak, release: your words appear at the cursor. Nothing ever leaves your machine.

## How it works

1. **Hold the hotkey** (default: `fn`) in any app and speak — or **double-tap** it for hands-free mode: the mic stays open (persistent "Recording" pill on screen) until you tap again.
2. Release. Audio is transcribed locally by **whisper.cpp** (Metal-accelerated, `large-v3-turbo`, German + English + 90 more languages).
3. The transcript is polished by **Apple's on-device language model** (filler words removed, punctuation fixed, self-corrections resolved — "Tuesday, no wait, Wednesday" → "Wednesday").
4. The result is pasted at your cursor. Your previous clipboard is restored.

## Build & run

```bash
./scripts/build-app.sh
open build/Dictator.app
```

On first launch:

- Grant **Microphone** and **Accessibility** when prompted (Accessibility powers the global hotkey and the paste).
- The Whisper model (~1.6 GB) downloads automatically — progress shows in the menu bar menu. One-time.
- If you use the `fn` hotkey, set *System Settings → Keyboard → "Press 🌐 key to" → **Do Nothing*** so it doesn't fight macOS dictation.

## Menu bar options

- **Hotkey** — `fn`, Right ⌘, or Right ⌥ (hold to talk)
- **Language** — auto-detect (default), English, German
- **Model** — Large v3 Turbo (best), Q5 (balanced), Small (fastest)
- **AI Cleanup** — on-device polish via Apple Intelligence; toggle off for raw Whisper output
- **Edit Dictionary…** — personal vocabulary, one `spoken = Written` rule per line (e.g. `jira = Jira`)
- **Recent Dictations** — last 10, click to copy
- **Launch at Login**

## Notes

- Requires macOS 26 (Tahoe) and Apple Silicon. AI Cleanup needs Apple Intelligence enabled.
- The app is ad-hoc signed: after rebuilding you may need to re-toggle Dictator in *System Settings → Privacy & Security → Accessibility*.
- Data lives in `~/Library/Application Support/Dictator/` (models, dictionary, history).
