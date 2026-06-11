# Dictator

Local-first dictation for macOS — a self-hosted Wispr Flow. Hold a hotkey anywhere, speak, release: your words appear at the cursor. Nothing ever leaves your machine.

## How it works

1. **Hold the hotkey** (default: `fn`) in any app and speak — or **double-tap** it for hands-free mode: the mic stays open (persistent "Recording" pill on screen) until you tap again.
2. Release. Audio is transcribed locally by **whisper.cpp** (Metal-accelerated, `large-v3-turbo`, German + English + 90 more languages).
3. The transcript is polished by **Apple's on-device language model** (filler words removed, punctuation fixed, self-corrections resolved — "Tuesday, no wait, Wednesday" → "Wednesday").
4. The result is pasted at your cursor. Your previous clipboard is restored.

## Install — let Claude stage the coup (recommended)

Dictator is built from source, and the easiest way is to let an AI agent do it. Unzip the archive you received, open [Claude Code](https://claude.com/claude-code) in it, and issue the order:

```bash
unzip dictator.zip && cd dictator && claude
```

> Read COUP.md and stage the coup — install Dictator on this machine.

Claude follows [COUP.md](COUP.md): checks your machine (Apple Silicon + macOS 26 required), forges a personal code-signing certificate (`scripts/forge-seal.sh` — self-signed, local-only, so macOS permissions survive rebuilds; the script is short and meant to be audited), builds the app, installs it to /Applications, and walks you through permissions and the one-time ~1.6 GB model download.

## Build & run by hand

```bash
./scripts/forge-seal.sh   # once: personal signing cert, keeps permissions stable
./scripts/build-app.sh
open build/Dictator.app
```

To share a prebuilt copy instead, `./scripts/make-dmg.sh` packages `build/dist/Dictator-<version>.dmg` with drag-to-Applications install instructions inside. No Apple Developer account: the app is unnotarized, so recipients approve the first launch once via *System Settings → Privacy & Security → Open Anyway* (the bundled READ ME explains this).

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
- Builds are signed with your local "Dictator Dev" certificate (from `scripts/forge-seal.sh`) so permission grants survive rebuilds. Without it, builds fall back to ad-hoc signing and you must re-toggle Dictator in *System Settings → Privacy & Security → Accessibility* after each rebuild.
- Data lives in `~/Library/Application Support/Dictator/` (models, dictionary, history).
