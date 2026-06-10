# Dictator — agent notes

Local-first dictation app for macOS (a self-hosted Wispr Flow clone). Menu bar app: hold a hotkey anywhere → speak → whisper.cpp transcribes locally → Apple's on-device LLM polishes → result is pasted at the cursor. No network after the one-time model download.

## Quick orientation

- Swift Package (no Xcode project). `swift build` compiles; `./scripts/build-app.sh` produces `build/Dictator.app` (required for TCC permissions — the raw binary won't get mic/accessibility grants).
- whisper.cpp comes in as a **binary XCFramework** SPM target pinned to a release URL + checksum in `Package.swift` (`import whisper` gives the C API). No C compilation here.
- Targets macOS 26 only (uses FoundationModels). Machine: M4 Pro, 24 GB.

## Source map (`Sources/Dictator/`)

| File | Responsibility |
|---|---|
| `main.swift` | NSApplication bootstrap, `.accessory` activation policy |
| `AppDelegate.swift` | All wiring: status item + menu, dictation state machine (idle → recording → processing), tap/hold/double-tap logic |
| `HotkeyListener.swift` | Global listen-only CGEvent tap; modifier keys via flagsChanged, regular keys via keyDown/keyUp (autorepeat filtered) |
| `Settings.swift` | UserDefaults-backed settings; `HotkeyConfig` (recorded key: keyCode + isModifier + label) |
| `SettingsWindow.swift` | SwiftUI settings: press-to-record shortcut field, live permission status rows |
| `AudioRecorder.swift` | AVAudioEngine tap → AVAudioConverter → 16 kHz mono Float32 buffer; emits RMS levels |
| `Transcriber.swift` | whisper.cpp C API wrapper on a serial queue; model load + transcribe |
| `ModelManager.swift` | Model catalog (large-v3-turbo default) + URLSession download with progress |
| `TextCleaner.swift` | Personal dictionary (`spoken = Written` lines) + conservative filler regex |
| `AICleanup.swift` | FoundationModels (on-device) polish pass; falls back to input on any failure |
| `Paster.swift` | Pasteboard swap + synthesized ⌘V + clipboard restore after 0.8 s |
| `Indicator.swift` | Floating click-through NSPanel pill: "Listening…" / "Recording — tap X to stop" / "Transcribing…" |
| `History.swift` | Last 50 dictations, JSON-persisted, shown in menu |

## Dictation state machine (AppDelegate)

- Hold ≥ 0.35 s → push-to-talk, release stops & processes.
- Tap < 0.35 s → mic stays open 0.4 s waiting for a second tap; none → discard.
- Second tap within 0.4 s → **locked hands-free mode**; next tap (key down) stops & processes. Audio from the first tap onward is kept.
- Recordings under 0.5 s of audio are discarded.

## Signing & TCC — the big gotcha

- macOS ties Accessibility/Microphone grants to the code signature. Ad-hoc signing broke grants on every rebuild; the stale Privacy-settings toggle then does nothing (toggling can't fix it).
- Fix in place: builds are signed with a self-signed **"Dictator Dev"** cert in the login keychain (created via openssl → legacy p12 → `security import` → `security add-trusted-cert -p codeSign`). `scripts/build-app.sh` uses it automatically, ad-hoc fallback if missing. Grants now survive rebuilds.
- If permissions ever get stuck anyway: `tccutil reset Accessibility dev.florian.Dictator` (same for `Microphone`), relaunch, re-grant. Remove zombie entries in System Settings with the − button.
- OpenSSL 3 p12 needs `-legacy` (or SHA1-3DES) or `security import` fails with "MAC verification failed".

## Other gotchas

- The whisper XCFramework zip nests the framework under `build-apple/`; SPM handles it. The dynamic `whisper.framework` must be copied into `Contents/Frameworks` and the binary needs the `@executable_path/../Frameworks` rpath — `build-app.sh` does both.
- `fn` hotkey fights macOS dictation: System Settings → Keyboard → "Press 🌐 key to" → Do Nothing.
- Filler regex deliberately excludes "um" and "er" (real German/English words). AI cleanup handles those contextually.
- FoundationModels needs Apple Intelligence enabled; `AICleanup.isAvailable` guards it and the menu shows why when unavailable.
- Whisper/ggml logs are silenced via `whisper_log_set`/`ggml_log_set` (`Transcriber.silenceLogs()`).
- App data: `~/Library/Application Support/Dictator/` (models ~1.6 GB, `dictionary.txt`, `history.json`).

## Verify a change

```bash
pkill -x Dictator; ./scripts/build-app.sh && open build/Dictator.app
```

Then: menu bar shows mic icon → menu says "Ready" (model load takes a few seconds) → hold fn in any text field and speak → text appears. Settings… (⌘,) shows live permission status. Memory footprint ~1.8 GB when the turbo model is loaded (that's normal).

## Not done yet / ideas floated

- No app icon (status item only).
- History menu copies to clipboard; no search/UI.
- Possible knobs: Q5 model for faster load, context-aware tone (Wispr feature), streaming transcription.
