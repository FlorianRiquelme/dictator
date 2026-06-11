# Improving German transcription quality (local-only)

Findings from 2026-06-11. Constraint: everything stays on-device — no cloud STT,
no bring-your-own-key providers.

## Root causes identified

1. **Greedy decoding.** `Transcriber.swift` used `WHISPER_SAMPLING_GREEDY`.
   The whisper.cpp CLI defaults to beam search (beam size 5) because greedy
   measurably degrades quality, worst on non-English audio.
2. **Language auto-detect.** The `language` default was unset (= auto). Whisper
   detects the language from the first 30 s window; short utterances or an
   English loanword at the start can misroute the whole clip — failures look
   like garbled/wrong-language output.
3. **Turbo's pruned decoder.** large-v3-turbo cut the decoder from 32 layers
   to 4; the distillation cost non-English languages disproportionately.
   German WER is notably worse than full large-v3.

## Done

- [x] Beam search (size 5): `whisper_full_default_params(WHISPER_SAMPLING_BEAM_SEARCH)`.
  ~1.5–2× decode time, fine on M4 Pro for dictation-length clips.
- [x] Language pinned to German on this machine (`defaults write
  dev.florian.Dictator language de`). Tradeoff: English dictation now decodes
  as German — switch back in Settings → Regime when needed.

## Open levers (in payoff order)

- **German fine-tuned turbo as a Scribes catalog entry.**
  [cstr/whisper-large-v3-turbo-german-ggml](https://huggingface.co/cstr/whisper-large-v3-turbo-german-ggml)
  is a ready ggml conversion of
  [primeline/whisper-large-v3-turbo-german](https://huggingface.co/primeline/whisper-large-v3-turbo-german)
  (fine-tuned on a large curated German corpus). Same size/speed as the current
  default, substantially better German. German-only — selectable scribe, not
  the default.
- **Full `ggml-large-v3.bin`** (3.1 GB, official repo): better German than
  turbo while staying multilingual; ~2–3× decode time, ~2× memory.
- **German initial prompt.** When language = de, prefix a short natural German
  sentence (e.g. "Dies ist ein Diktat auf Deutsch.") to the dictionary terms
  fed via `initial_prompt` — biases orthography/punctuation. Essentially free.
- **Apple SpeechAnalyzer / SpeechTranscriber (macOS 26)** as an alternative
  engine next to whisper.cpp: on-device, supports German, built for dictation,
  no model hosting. Prototype + benchmark against whisper on real German audio
  before investing (Florian is prototyping this).

## Ruled out (mostly)

- Silero VAD clipping word onsets: would show as dropped first syllables, not
  broad quality loss. Only revisit if segment-start words go missing.
