# Dictator — agent notes

Local-first dictation app for macOS (a self-hosted Wispr Flow clone). Menu bar app: hold a hotkey anywhere → speak → whisper.cpp transcribes locally → Apple's on-device LLM polishes → result is pasted at the cursor. No network after the one-time model download.

## Design context

Register: **product** (design serves the task). The personality is a fictional one-party state where **the user is the Dictator** and the app is the grovelling apparatus — flattery flows to the user. Aesthetic is **Soviet Constructivist agitprop**: oxblood red carries identity, ink-on-bone-paper carries text, one stroke of imperial gold marks ceremony. Themed chrome over standard layouts; the bit never costs a click, a paste, or legibility (function holds the veto). Cartoon tyranny only — never real regimes/flags/insignia.

Tokens and reusable views live in `Sources/Dictator/Theme.swift` (`Palette`, `Spacing`, the `.banner`/`.decree`/`.ledger` fonts, `BannerHeader`, `SectionSeal`, `StampText`, `DecreeButtonStyle`). Full strategic + visual contract: `PRODUCT.md` and `DESIGN.md` at the repo root — read them before touching UI. Note: live-recording tint was migrated off `matrixGreen` to oxblood/gold (state is also carried by icon + label, never color alone).

## Quick orientation

- Installing Dictator for a new user (not developing on it)? Follow `COUP.md` — the agent-facing install runbook.
- Swift Package (no Xcode project). `swift build` compiles; `./scripts/build-app.sh` produces `build/Dictator.app` (required for TCC permissions — the raw binary won't get mic/accessibility grants).
- `./scripts/make-dmg.sh` packages a shippable `build/dist/Dictator-<version>.dmg` (app + Applications symlink + install README). Unnotarized by design (no dev account); recipients use Privacy & Security → "Open Anyway" once — the in-DMG README covers it.
- whisper.cpp comes in as a **binary XCFramework** SPM target pinned to a release URL + checksum in `Package.swift` (`import whisper` gives the C API). No C compilation here.
- Targets macOS 26 only (uses FoundationModels). Machine: M4 Pro, 24 GB.

## Source map (`Sources/Dictator/`)

| File | Responsibility |
|---|---|
| `main.swift` | NSApplication bootstrap, `.accessory` activation policy |
| `AppDelegate.swift` | All wiring: status item + menu, dictation state machine (idle → recording → processing), tap/hold/double-tap logic, sound feedback |
| `AppState.swift` | ObservableObject with the model lifecycle phase, shared by menu/settings/onboarding |
| `HotkeyListener.swift` | Global CGEvent tap (active, not listen-only); the shortcut is a chord of any keys — each constituent tracked via flagsChanged (modifiers) or keyDown/keyUp; chord is down while all keys are held; key events that complete the chord are swallowed so combos don't type into the frontmost app; also fires `onEscape` |
| `Settings.swift` | UserDefaults-backed settings; `HotkeyConfig` (array of `HotkeyKey`: keyCode + isModifier + label; legacy single-key and flags-combo JSON still decodes); onboarding flag; all-time stats counters |
| `SettingsWindow.swift` | SwiftUI settings, 3 tabs (dictator-themed labels): Regime (shortcut, language, AI cleanup, sounds, login item, permissions), Scribes (models: download/select/delete with progress), Censorship (dictionary editor) |
| `Onboarding.swift` | First-run 3-step flow (permissions → model download → try-it field); gated by `Settings.onboardingDone` |
| `AudioRecorder.swift` | AVAudioEngine tap → AVAudioConverter → 16 kHz mono Float32 buffer; emits RMS levels |
| `Transcriber.swift` | whisper.cpp C API wrapper on a serial queue; model load + transcribe; dictionary written forms fed as `initial_prompt`; Silero VAD (via `params.vad`) drops non-speech audio so silence yields no segments |
| `ModelManager.swift` | Model catalog (large-v3-turbo default) + URLSession download with progress |
| `TextCleaner.swift` | Personal dictionary (`spoken = Written` lines) + conservative filler regex; `vocabularyPrompt()` exposes written forms for whisper |
| `AICleanup.swift` | FoundationModels (on-device) polish pass; falls back to input on any failure; `edit(selection:speech:)` voice-edits selected text (model decides instruction vs. replacement dictation) |
| `Selection.swift` | Reads the focused element's selected text via AX; nil if nothing selected, app doesn't expose it, or > 4000 chars |
| `Paster.swift` | Pasteboard swap + synthesized ⌘V + clipboard restore after 0.8 s |
| `Indicator.swift` | Floating click-through NSPanel pill: live waveform while recording, lock state ("Martial Law"), transient success flash (random propaganda line from `AppDelegate.propaganda`, gold laurels) and failure hints — never disappears silently |
| `History.swift` | Last 50 dictations (final + raw text + duration), JSON-persisted; all-time stats (words, WPM, time saved) |
| `HistoryWindow.swift` | History window: stats header, search, raw-vs-cleaned comparison, copy |

## Dictation state machine (AppDelegate)

- Hold ≥ 0.35 s → push-to-talk, release stops & processes.
- Tap < 0.35 s → mic stays open 0.4 s waiting for a second tap; none → discard (pill flashes a "hold to dictate" hint).
- Second tap within 0.4 s → **locked hands-free mode**; next tap (key down) stops & processes. Audio from the first tap onward is kept.
- Esc during recording → cancel (Esc is deliberately passed through the tap, so the frontmost app also receives it; Esc is also the only key that can't be part of a chord — it cancels shortcut recording too).
- Recordings under 0.5 s of audio are discarded with a "too short" flash; empty transcriptions flash "didn't catch that".
- If text is selected when recording starts (and AI cleanup is on), the speech goes through `AICleanup.edit`: instructions ("make this shorter") rewrite the selection, anything else is treated as replacement dictation. Falls back to the normal polish path if the edit pass fails.

## Signing & TCC — the big gotcha

- macOS ties Accessibility/Microphone grants to the code signature. Ad-hoc signing broke grants on every rebuild; the stale Privacy-settings toggle then does nothing (toggling can't fix it).
- Fix in place: builds are signed with a self-signed **"Dictator Dev"** cert in the login keychain, created by `scripts/forge-seal.sh` (openssl → p12 with `-legacy` fallback for LibreSSL → `security import` → `security add-trusted-cert -p codeSign`). `scripts/build-app.sh` uses it automatically, ad-hoc fallback if missing. Grants now survive rebuilds. Each user forges their own — the key never leaves the machine.
- If permissions ever get stuck anyway: `tccutil reset Accessibility dev.florian.Dictator` (same for `Microphone`), relaunch, re-grant. Remove zombie entries in System Settings with the − button.
- OpenSSL 3 p12 needs `-legacy` (or SHA1-3DES) or `security import` fails with "MAC verification failed".

## Other gotchas

- The whisper XCFramework zip nests the framework under `build-apple/`; SPM handles it. The dynamic `whisper.framework` must be copied into `Contents/Frameworks` and the binary needs the `@executable_path/../Frameworks` rpath — `build-app.sh` does both.
- `fn` hotkey fights macOS dictation: System Settings → Keyboard → "Press 🌐 key to" → Do Nothing.
- Filler regex deliberately excludes "um" and "er" (real German/English words). AI cleanup handles those contextually.
- FoundationModels needs Apple Intelligence enabled; `AICleanup.isAvailable` guards it and the menu shows why when unavailable.
- Whisper/ggml logs are silenced via `whisper_log_set`/`ggml_log_set` (`Transcriber.silenceLogs()`).
- Silence hallucinations ("you", "Vielen Dank."): `whisper_full_get_segment_no_speech_prob` always returns 0 for this build/model (verified empirically with a zeros-input probe), so OpenAI's no-speech heuristic can't work — and hallucinated segments are *high*-confidence, so logprob filters can't either. The fix is Silero VAD (`params.vad` + ~1 MB `ggml-silero-v5.1.2.bin`, quietly downloaded by `ModelManager.ensureVADModel()` into `models/`); silence then produces zero segments. If the VAD file is missing (download failed), transcription still works, just without the silence guard.
- ggml's Metal backend SIGABRTs in an exit-time static destructor (`ggml_metal_rsets_free`) once a model was loaded — any normal `exit()` (menu Quit) crashed. `applicationShouldTerminate` calls `_exit(0)` to skip atexit teardown; all persistent state is written at mutation time.
- AppKit's layout-loop guard ("more Update Constraints in Window passes than there are views") crashed the resizable history window. Three feeders, all to avoid in SwiftUI-in-NSWindow code here: NSHostingView driving window size via constraints (set `hostingView.sizingOptions = []` + `contentMinSize` for resizable windows), views inserted/removed on hover inside List rows (toggle `.opacity` instead), and auto-updating `Text(date, format: .relative)` in rows.
- Accessory apps have no main menu, so key equivalents (⌘V/⌘C/⌘A) do nothing in Dictator's own windows — including the synthesized ⌘V from `Paster` when dictating into the onboarding try-it field. `main.swift` installs an invisible Edit menu to fix this; don't remove it.
- App data: `~/Library/Application Support/Dictator/` (models ~1.6 GB, `dictionary.txt`, `history.json`).

## Verify a change

```bash
pkill -x Dictator; ./scripts/build-app.sh && open build/Dictator.app
```

Then: menu bar shows mic icon → menu says "Ready" (model load takes a few seconds) → hold fn in any text field and speak → text appears. Settings… (⌘,) shows live permission status. Memory footprint ~1.8 GB when the turbo model is loaded (that's normal).

## Not done yet / ideas floated

- No app icon (status item only).
- Possible knobs: Q5 model for faster load, context-aware tone (Wispr feature), streaming transcription.
- German quality: beam search + pinned language are done; remaining levers (German-finetuned turbo ggml, full large-v3, German initial prompt, SpeechAnalyzer engine prototype) in `docs/german-transcription.md`.
