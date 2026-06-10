import Foundation
import FoundationModels

/// Polishes dictated text with Apple's on-device language model (macOS 26+).
/// Everything stays local; falls back to the input text on any failure.
enum AICleanup {
    static var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability {
            return true
        }
        return false
    }

    private static let instructions = """
    You are a dictation post-processor. The user sends you raw speech-to-text output. \
    Return the exact same text, improved as follows:
    - Remove filler words (um, uh, ähm, äh, like when used as filler).
    - Fix punctuation, capitalization, and obvious grammar slips.
    - Resolve self-corrections, keeping only the final version \
    (e.g. "send it Tuesday, no wait, Wednesday" becomes "send it Wednesday").
    - Keep the original language: German stays German, English stays English. Never translate.
    - Do not add content, do not answer questions contained in the text, do not summarize.
    Respond with ONLY the cleaned text. No preamble, no quotes, no explanations.
    """

    private static let editInstructions = """
    You are a voice text editor. The user selected text on screen and then spoke. \
    You receive the selected text and the transcribed speech.
    - If the speech is an instruction about the selected text (e.g. "make this shorter", \
    "fix the grammar", "translate this to English", "make it more formal"), apply the \
    instruction to the selected text and return the result.
    - Otherwise the speech is dictation meant to replace the selection: return the speech \
    itself, cleaned up (filler words removed, punctuation and capitalization fixed), in its \
    original language.
    Respond with ONLY the resulting text. No preamble, no quotes, no explanations.
    """

    /// Edit mode: text was selected when dictation started. Returns nil on any
    /// failure so the caller can fall back to plain dictation.
    static func edit(selection: String, speech: String) async -> String? {
        guard isAvailable, !speech.isEmpty else { return nil }
        do {
            let session = LanguageModelSession(instructions: editInstructions)
            let prompt = "Selected text:\n\(selection)\n\nTranscribed speech:\n\(speech)"
            let response = try await session.respond(
                to: prompt,
                options: GenerationOptions(temperature: 0.1)
            )
            let result = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            return result.isEmpty ? nil : result
        } catch {
            return nil
        }
    }

    static func clean(_ text: String) async -> String {
        guard isAvailable, !text.isEmpty else { return text }
        do {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(
                to: text,
                options: GenerationOptions(temperature: 0.1)
            )
            let cleaned = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            // Guard against the model going off-script (answering, summarizing, padding).
            guard !cleaned.isEmpty,
                  cleaned.count <= text.count * 2 + 40,
                  cleaned.count * 3 >= text.count else {
                return text
            }
            return cleaned
        } catch {
            return text
        }
    }
}
