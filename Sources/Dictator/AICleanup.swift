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
