import Foundation

struct WhisperModel {
    let id: String
    let label: String
    let fileName: String
    let url: URL
    let sizeMB: Int

    static let all: [WhisperModel] = [
        WhisperModel(
            id: "large-v3-turbo",
            label: "Large v3 Turbo — best quality (1.6 GB)",
            fileName: "ggml-large-v3-turbo.bin",
            url: URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin")!,
            sizeMB: 1624
        ),
        WhisperModel(
            id: "large-v3-turbo-q5_0",
            label: "Large v3 Turbo Q5 — balanced (0.6 GB)",
            fileName: "ggml-large-v3-turbo-q5_0.bin",
            url: URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin")!,
            sizeMB: 574
        ),
        WhisperModel(
            id: "small",
            label: "Small — fastest (0.5 GB)",
            fileName: "ggml-small.bin",
            url: URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small.bin")!,
            sizeMB: 488
        ),
    ]

    static let defaultModel = all[0]

    static func byID(_ id: String) -> WhisperModel {
        all.first { $0.id == id } ?? defaultModel
    }
}

final class ModelManager: NSObject, URLSessionDownloadDelegate {
    var onProgress: ((Double) -> Void)?
    var onFinished: ((URL?) -> Void)?

    private var session: URLSession?
    private var destination: URL?

    private(set) var isDownloading = false

    var modelsDirectory: URL {
        let dir = Settings.supportDirectory.appendingPathComponent("models", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func localURL(for model: WhisperModel) -> URL {
        modelsDirectory.appendingPathComponent(model.fileName)
    }

    func isDownloaded(_ model: WhisperModel) -> Bool {
        FileManager.default.fileExists(atPath: localURL(for: model).path)
    }

    // MARK: - Silero VAD model (~1 MB)

    // Dropping non-speech audio before whisper is the only reliable silence
    // guard — whisper's own per-segment no_speech_prob is always 0 for this
    // model/build, and silence hallucinations ("you") are high-confidence.
    private static let vadFileName = "ggml-silero-v5.1.2.bin"
    private static let vadURL = URL(string: "https://huggingface.co/ggml-org/whisper-vad/resolve/main/ggml-silero-v5.1.2.bin")!

    /// Path for Transcriber, nil until the model exists (VAD is then skipped).
    var vadModelPath: String? {
        let path = modelsDirectory.appendingPathComponent(Self.vadFileName).path
        return FileManager.default.fileExists(atPath: path) ? path : nil
    }

    /// Quietly downloads the VAD model if missing; tiny enough to need no
    /// progress UI. Transcription picks it up via `vadModelPath` once present.
    func ensureVADModel() {
        guard vadModelPath == nil else { return }
        let destination = modelsDirectory.appendingPathComponent(Self.vadFileName)
        URLSession.shared.downloadTask(with: Self.vadURL) { location, response, _ in
            guard let location,
                  (response as? HTTPURLResponse)?.statusCode == 200 else { return }
            try? FileManager.default.moveItem(at: location, to: destination)
        }.resume()
    }

    func download(_ model: WhisperModel) {
        guard !isDownloading else { return }
        isDownloading = true
        destination = localURL(for: model)
        let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
        self.session = session
        session.downloadTask(with: model.url).resume()
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let progress = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
        DispatchQueue.main.async { self.onProgress?(progress) }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {
        guard let destination else { return }
        try? FileManager.default.removeItem(at: destination)
        do {
            try FileManager.default.moveItem(at: location, to: destination)
            DispatchQueue.main.async {
                self.isDownloading = false
                self.onFinished?(destination)
            }
        } catch {
            DispatchQueue.main.async {
                self.isDownloading = false
                self.onFinished?(nil)
            }
        }
        session.finishTasksAndInvalidate()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard error != nil else { return }
        DispatchQueue.main.async {
            self.isDownloading = false
            self.onFinished?(nil)
        }
        session.finishTasksAndInvalidate()
    }
}
