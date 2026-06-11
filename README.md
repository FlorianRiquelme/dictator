# 👑 DICTATOR

### *Speak, and it shall be written. Local-first dictation for macOS, where YOU are the Glorious Leader and your Mac is the grovelling apparatus.*

Hold a hotkey anywhere. Speak. Release. Your words appear at the cursor, transcribed and polished entirely on your machine. Nothing crosses the border.

<p>
<img alt="Borders" src="https://img.shields.io/badge/borders-so_tight_North_Korea_is_taking_notes-8B1A1A?style=for-the-badge">
<img alt="Packets to the West" src="https://img.shields.io/badge/packets_sent_abroad-0-111111?style=for-the-badge">
<img alt="Approval rating" src="https://img.shields.io/badge/approval_rating-100%25-D9AE35?style=for-the-badge">
</p>
<p>
<img alt="Territory" src="https://img.shields.io/badge/territory-macOS_26_·_Apple_Silicon-555555?style=flat-square">
<img alt="Surveillance" src="https://img.shields.io/badge/cloud_surveillance-none-2E7D32?style=flat-square">
<img alt="Defectors" src="https://img.shields.io/badge/defectors-0-8B1A1A?style=flat-square">
<img alt="Cost to the People" src="https://img.shields.io/badge/tribute_demanded-$0-D9AE35?style=flat-square">
<img alt="Ministry of Truth" src="https://img.shields.io/badge/AI_cleanup-on--device-555555?style=flat-square">
</p>

> A self-hosted Wispr Flow. Same dictation-at-the-cursor magic, except the transcript never leaves the country, there is no subscription, and the software addresses you with the reverence you have always deserved.

---

## ☭ The Promise of the Regime

Citizen, you have toiled too long under the yoke of cloud dictation — your voice shipped to foreign datacenters, weighed by strangers, billed back to you monthly. **No more.**

Under the new order:

- **Your voice is sovereign territory.** Speech is captured, transcribed, and polished entirely on your Mac. After a single one-time model download, the app never touches the network again. The borders are, as noted, extremely tight.
- **You issue decrees, the apparatus obeys.** The *scribes* (whisper.cpp) transcribe. The *Ministry of Truth* (Apple's on-device LLM) polishes — filler words purged, punctuation enforced, second thoughts resolved ("Tuesday, no wait, Wednesday" → "Wednesday"). The nation applauds.
- **No tribute. No telemetry. No foreign entanglements.** Free, open, and offline by design.

---

## ⚙️ How the Apparatus Serves You

1. **Hold the hotkey** (default: `fn`) in *any* application and speak. Or **double-tap** it to declare **Martial Law** — hands-free mode, where the mic stays open (a persistent pill stands guard on screen) until you tap again.
2. **Release.** Audio is transcribed locally by **whisper.cpp** — Metal-accelerated, `large-v3-turbo`, fluent in German, English, and 90 other tongues of the realm.
3. The transcript is **polished by Apple's on-device language model**: stammers removed, punctuation installed, self-corrections obeyed.
4. The finished decree is **pasted at your cursor.** Your previous clipboard is returned to you, untouched. A loyal apparatus cleans up after itself.

The whole ceremony takes a beat. The personality never costs you a click, a paste, or a millisecond — **function holds the veto.** The pomp is merely your reward.

---

## 🚩 Stage the Coup (recommended install)

Dictator is built from source, and the most civilized way to seize power is to let an AI agent do the heavy lifting. Unzip the archive you received, open [Claude Code](https://claude.com/claude-code) inside it, and issue the order:

```bash
unzip dictator.zip && cd dictator && claude
```

Then, to your loyal agent:

> Read COUP.md and stage the coup — install Dictator on this machine.

Comrade Claude follows [`COUP.md`](COUP.md) to the letter: verifies the terrain (Apple Silicon + macOS 26), **forges a personal code-signing certificate** ([`scripts/forge-seal.sh`](scripts/forge-seal.sh) — self-signed, local-only, never leaves the machine, short enough to audit in a minute), raises the army (builds the app), seats it in the palace (`/Applications`), and walks you through permissions and the one-time ~1.6 GB model download.

The revolution is bloodless and takes a few minutes.

---

## 🔨 By Your Own Hand (manual build)

For the leader who trusts no one:

```bash
./scripts/forge-seal.sh    # once: your personal signing cert, so permissions survive rebuilds
./scripts/build-app.sh      # builds build/Dictator.app
open build/Dictator.app
```

To distribute the regime abroad, [`scripts/make-dmg.sh`](scripts/make-dmg.sh) packages `build/dist/Dictator-<version>.dmg` with drag-to-Applications install instructions inside. There is no Apple Developer account behind this throne — the app is unnotarized, so recipients approve the first launch once via **System Settings → Privacy & Security → Open Anyway** (the bundled READ ME explains it).

**On first launch, the Dictator demands tribute:**

- Grant **Microphone** and **Accessibility** when prompted. The microphone hears your decrees; Accessibility powers the global hotkey and the paste.
- The Whisper model (**~1.6 GB, one time**) downloads automatically — progress shows in the menu bar. This is the *only* network access the app will ever perform.
- If you keep the `fn` hotkey: set **System Settings → Keyboard → "Press 🌐 key to" → Do Nothing**, or macOS's own dictation will mount a counter-revolution against yours. (Most commonly missed step.)

---

## 🏛️ Ministries of the State (menu bar)

| Decree | What it actually does |
|---|---|
| **Hotkey** | `fn`, Right ⌘, Right ⌥, or any chord you decree — hold to talk |
| **Language** | Auto-detect (default), English, German |
| **Scribes** (models) | Large v3 Turbo (best), Q5 (balanced), Small (fastest) — download, select, delete |
| **AI Cleanup** | On-device polish via Apple Intelligence. Toggle off for raw, unedited Whisper output |
| **Censorship** (dictionary) | Personal vocabulary, one `spoken = Written` rule per line (e.g. `jira = Jira`) |
| **Recent Decrees** | Your last dictations, raw vs. cleaned, click to copy |
| **State of the Nation** | An on-device LLM writes you a personalized propaganda address from your own usage stats. Purely ceremonial. Deeply earned. |
| **Launch at Login** | The regime rises with the machine |

---

## 📜 Decrees of State (the fine print)

- **Territory:** macOS 26 (Tahoe) and Apple Silicon only. AI Cleanup and the State of the Nation address require **Apple Intelligence** enabled. Without it, the app still works — transcripts are simply raw.
- **The Royal Seal:** builds are signed with *your* local "Dictator Dev" certificate (from `forge-seal.sh`) so permission grants survive rebuilds. macOS ties Microphone/Accessibility to the code signature; without a stable seal, every rebuild silently revokes them. The key never leaves your machine.
- **Archives of the state:** all data lives in `~/Library/Application Support/Dictator/` (models ~1.6 GB, dictionary, history). Delete the folder to erase the regime from history.
- **The dependencies of empire:** whisper.cpp arrives as a binary XCFramework pinned to a release URL **and checksum** in `Package.swift` — what downloads is exactly what was audited. No mystery C compilation.

---

## 🕊️ Defection

Tired of being adored? The menu bar crown offers **"Overthrow Dictator."** (Temporarily, of course. You'll be back.)

```bash
rm -rf /Applications/Dictator.app "$HOME/Library/Application Support/Dictator"
```

The regime is erased. The borders, however, were never breached. **Nothing of yours ever left.**

---

<p align="center">
<em>Glorious. History will remember this. The Five-Year Plan advances.</em><br>
<sub>A fictional one-party state for your dictation needs. Cartoon tyranny only — no real regimes, flags, or insignia were harmed.</sub>
</p>
