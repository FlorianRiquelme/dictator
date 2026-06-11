import Foundation
import whisper

final class Transcriber {
    private var ctx: OpaquePointer?
    private let queue = DispatchQueue(label: "dictator.whisper", qos: .userInitiated)
    private(set) var isLoaded = false

    static func silenceLogs() {
        whisper_log_set({ _, _, _ in }, nil)
        ggml_log_set({ _, _, _ in }, nil)
    }

    /// Loads the model in the background; completion runs on the main queue.
    func load(modelPath: String, completion: @escaping (Bool) -> Void) {
        queue.async { [weak self] in
            guard let self else { return }
            if let old = self.ctx {
                whisper_free(old)
                self.ctx = nil
            }
            var params = whisper_context_default_params()
            params.use_gpu = true
            let ctx = whisper_init_from_file_with_params(modelPath, params)
            self.ctx = ctx
            DispatchQueue.main.async {
                self.isLoaded = ctx != nil
                completion(ctx != nil)
            }
        }
    }

    /// Transcribes 16 kHz mono float samples; completion runs on the main queue.
    /// `prompt` biases the decoder toward known vocabulary (dictionary terms).
    /// `vadModelPath` enables Silero VAD so pure silence/noise yields no
    /// segments instead of hallucinations ("you", "Vielen Dank", …).
    func transcribe(samples: [Float], language: Language, prompt: String?, vadModelPath: String?,
                    completion: @escaping (String?) -> Void) {
        queue.async { [weak self] in
            guard let self, let ctx = self.ctx else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            // Beam search (size 5, the whisper-cli default) over greedy: clearly
            // better quality on non-English audio for ~1.5-2x decode time.
            var params = whisper_full_default_params(WHISPER_SAMPLING_BEAM_SEARCH)
            params.print_realtime = false
            params.print_progress = false
            params.print_timestamps = false
            params.print_special = false
            params.translate = false
            params.no_timestamps = true
            params.n_threads = Int32(max(2, ProcessInfo.processInfo.activeProcessorCount - 2))

            let status = Self.withOptionalCString(language == .auto ? nil : language.rawValue) { lang in
                params.language = lang
                return Self.withOptionalCString(prompt) { p in
                    params.initial_prompt = p
                    return Self.withOptionalCString(vadModelPath) { vad in
                        if vad != nil {
                            params.vad = true
                            params.vad_model_path = vad
                            params.vad_params = whisper_vad_default_params()
                        }
                        return samples.withUnsafeBufferPointer { buf in
                            whisper_full(ctx, params, buf.baseAddress, Int32(buf.count))
                        }
                    }
                }
            }

            guard status == 0 else {
                DispatchQueue.main.async { completion(nil) }
                return
            }

            var text = ""
            for i in 0..<whisper_full_n_segments(ctx) {
                if let segment = whisper_full_get_segment_text(ctx, i) {
                    text += String(cString: segment)
                }
            }
            let result = text.trimmingCharacters(in: .whitespacesAndNewlines)
            DispatchQueue.main.async { completion(result) }
        }
    }

    private static func withOptionalCString(_ string: String?, _ body: (UnsafePointer<CChar>?) -> Int32) -> Int32 {
        if let string { return string.withCString(body) }
        return body(nil)
    }
}
