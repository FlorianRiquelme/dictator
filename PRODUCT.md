# Product

## Register

product

## Users

macOS power users who want Wispr-Flow-grade dictation that never leaves the machine: developers, writers, privacy-conscious professionals on Apple Silicon. Their context is mid-task in some *other* app, a browser, an editor, a chat box. Dictator is a tool they reach through, not a destination they sit in. They hold a hotkey, speak, and expect text at the cursor a beat later. They open Settings rarely, glance at the floating indicator constantly, and visit History occasionally to admire their own throughput.

## Product Purpose

Local-first dictation for macOS. Hold a hotkey anywhere, speak, whisper.cpp transcribes on-device, Apple's on-device foundation model polishes, the result is pasted at the cursor. Both run entirely on the Mac's Neural Engine — the FoundationModels framework exposes only the local model, never Private Cloud Compute or ChatGPT — so your speech and text are never uploaded. The only network access is the one-time model download. Success is the tool disappearing into the task: fast, accurate, private, and never in the way. The personality is the reward layer on top of a tool that has to be genuinely good first.

## Brand Personality

A fictional one-party state where **the user is the Dictator** and the software is the grovelling apparatus. Three words: **pompous, deadpan, devoted.** The app addresses the user as the Glorious Leader whose every utterance is a decree; the scribes (whisper) transcribe, the Ministry (the LLM) polishes, and the nation applauds each result. The humor is in the gap between a mundane act (dictating a Slack message) and the regime's overblown ceremony around it ("HISTORY WILL REMEMBER THIS"). Voice is dry, never zany; the propaganda is funniest delivered with a straight face. Visually it speaks Soviet Constructivist agitprop: oxblood red, ink black, bone paper, one stroke of imperial gold.

## Anti-references

- **Real-regime imagery.** No actual historical dictators, real flags, real anthems, hammer-and-sickle, swastika-adjacent marks, or references to real atrocities. The state is fictional and cartoonish. It should make people grin, never wince. Generic motifs only: stars, laurels, crowns, seals, banners, rays.
- **Daily-use friction.** No joke that costs a click, blocks a paste, delays transcription, or hides a control behind a gag. The core flow stays as fast as a plain dictation app. Function wins every collision.
- **Forgetting the joke.** No surface should read as generic, un-themed macOS SaaS. Every window carries the regime somewhere, in a label, a seal, a line of copy, or an accent.
- **Illegible for style.** No contrast or readability sacrificed for aesthetics: no walls of all-caps body text, no low-contrast gold-on-cream for anything you must read, no tiny condensed display type as UI labels. Agitprop discipline, not agitprop clutter.
- Not Wispr Flow's calm pastel SaaS minimalism. Not "AI app" purple gradients. Not neon-on-black hacker terminal. Not whimsical rounded-everything consumer cuteness.

## Design Principles

1. **The user is the Dictator.** All flattery flows toward the user. They issue decrees; the scribes obey; the nation applauds. The software grovels, the user rules. This is what keeps "dictator" warm and funny instead of menacing, the regime serves *you*.
2. **Function holds the veto.** The bit never costs a click, a paste, or legibility. When personality and the task collide, the task wins, silently and every time.
3. **Commit to the bit, everywhere.** Familiar layouts, unfamiliar voice. Every surface carries the regime in at least one place. There are no un-themed corners, but the theme lives in copy, color, and accents, not in reinvented controls.
4. **Cartoon tyranny, never the real thing.** The satire targets a fictional Glorious Leader. Keep it absurd and generic; the moment it could be mistaken for a real regime, it has failed.
5. **Loud in voice, disciplined in form.** Constructivist restraint: few colors, strong type, generous negative space, hard angles. Personality comes from a deadpan line and a gold seal, not from filling the screen.

## Accessibility & Inclusion

- Target WCAG AA contrast for all functional text. Oxblood ink on bone passes; **imperial gold is decorative/large-only** and never carries body text on light surfaces (it fails AA there). Gold for text is permitted only on dark surfaces (the indicator pill).
- **Never encode state in color alone.** Recording vs. locked vs. error must also differ by icon and label (mic / lock / slash), because red-gold-green palettes are a color-blindness trap. (This is the reason to retire `matrixGreen` for recording and let icon + motion carry state.)
- Respect `reduce-motion`: the "stamp" success animation degrades to a simple fade; the live waveform reduces amplitude animation but the pill still appears.
- Respect Increase Contrast and Dynamic Type where SwiftUI provides it; display type is set in points but body/label text should scale.
- The propaganda is always cosmetic. No instruction, error, or permission prompt is ever phrased *only* as a joke; the literal meaning is always legible underneath the flavor.
