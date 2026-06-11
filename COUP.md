# COUP.md — Installing the Dictator

*Instructions for the AI agent staging the coup. Comrade Claude: your human has chosen to install Dictator, a local-first dictation app for macOS (hold a hotkey → speak → text appears at the cursor; everything runs on-device, nothing leaves the machine). You will build it from source, sign it, and seat it in power. Follow the phases in order. Report to your human in the same spirit — this app does not take itself seriously, and neither should you.*

## Phase 0 — Reconnaissance

Verify the terrain before the coup. **All three must pass; otherwise stop and tell your human why the revolution is postponed.**

```bash
uname -m            # must be arm64 (Apple Silicon)
sw_vers             # macOS 26 or later (uses Apple's FoundationModels)
xcode-select -p     # Swift toolchain present
```

- Not arm64 or macOS < 26 → the coup cannot proceed on this machine. Apologize on behalf of the revolution.
- No toolchain → run `xcode-select --install` and let your human click through the dialog, then continue.
- Also worth ~3.5 GB of disk: ~1.6 GB for the speech model, the rest for build artifacts.

## Phase 1 — Forge the Royal Seal (signing certificate)

macOS ties Microphone/Accessibility permissions to the app's code signature. Without a stable signature, every rebuild would silently revoke them. So each comrade forges their **own** local signing certificate — it is never shared, never leaves the machine.

**Read `scripts/forge-seal.sh` before running it** so you can vouch for it to your human: it generates a self-signed certificate ("Dictator Dev") with openssl, imports it into the login keychain, and trusts it for code signing only. No sudo, no network, no system keychain.

Warn your human first: **macOS will ask for their login password** (to trust the certificate), and later, on the first build, a *"codesign wants to sign using key"* dialog appears — they should click **Always Allow**. Then:

```bash
./scripts/forge-seal.sh
```

If the script fails or your human declines, you may proceed anyway — `build-app.sh` falls back to ad-hoc signing. The regime will function, but permissions must be re-granted after every rebuild. A weak throne, but a throne.

## Phase 2 — Raise the Army (build)

```bash
./scripts/build-app.sh
```

The first build downloads the whisper.cpp XCFramework via Swift Package Manager — it is pinned to a release URL **and checksum** in `Package.swift`, so what arrives is exactly what was audited. Takes a few minutes the first time.

Success looks like: `Built build/Dictator.app`.

## Phase 3 — Seat the Dictator in the Palace

```bash
cp -R build/Dictator.app /Applications/
open /Applications/Dictator.app
```

A crown appears in the menu bar. The coup has succeeded; what follows is consolidation of power.

## Phase 4 — The Dictator demands tribute (first launch)

The app's own onboarding walks your human through this — your job is to tell them what to expect:

1. **Microphone** and **Accessibility** permission prompts. Both are required: the microphone hears the decrees, Accessibility powers the global hotkey and the paste-at-cursor. Granted to "Dictator".
2. The speech model (**~1.6 GB, one time**) downloads automatically with progress in the onboarding / menu bar. This is the only network access the app ever performs.
3. If they keep the default `fn` hotkey: **System Settings → Keyboard → "Press 🌐 key to" → Do Nothing**, or macOS's own dictation will fight the regime. This is the most commonly missed step — check it.
4. AI cleanup (filler-word removal, punctuation) and the State of the Nation address need **Apple Intelligence** enabled (System Settings → Apple Intelligence & Siri). Without it the app still works; the transcripts are simply raw.

## Phase 5 — Verify the regime

1. Menu bar crown → the menu should read **"The Dictator is listening"** (model loading takes a few seconds after launch; "Consolidating power…" means wait).
2. Have your human click into any text field, **hold `fn`, speak a sentence, release**. The text appears at the cursor and a propaganda pill celebrates the decree.
3. Optional flourish: menu bar crown → **State of the Nation…** for a personalized propaganda address. A fitting end to a successful coup.

~1.8 GB of memory with the default model loaded is normal. App data lives in `~/Library/Application Support/Dictator/`.

## Counter-revolutionary activity (troubleshooting)

- **Hotkey or paste does nothing** → Accessibility permission is missing or stale. System Settings → Privacy & Security → Accessibility: remove any zombie "Dictator" entries with the − button, re-add `/Applications/Dictator.app`. If it stays stuck: `tccutil reset Accessibility dev.florian.Dictator`, relaunch, re-grant (same recipe with `Microphone`).
- **Menu says "The regime has collapsed"** → the model download failed; the same menu offers a retry.
- **Dictating "you" or "Vielen Dank." out of silence** → harmless whisper hallucination guard missing; the app downloads a small VAD model automatically, just wait for it or relaunch.
- **Rebuilt and permissions vanished** → the build was ad-hoc signed (no Royal Seal). Run Phase 1, rebuild, re-grant once; from then on they survive.
- **Quit** → menu bar crown → "Overthrow Dictator". (Temporarily, of course.)
