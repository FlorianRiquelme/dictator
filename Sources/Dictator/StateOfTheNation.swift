import AppKit
import SwiftUI
import FoundationModels

/// "State of the Nation" — feeds the all-time dictation stats to the on-device
/// model and has the Ministry of Information write a short propaganda
/// communiqué. Pure gimmick; fully local like everything else.
enum StateOfTheNation {
    private static let instructions = """
    You are the Ministry of Information of a gloriously over-the-top fictional regime. \
    The Supreme Leader dictates text instead of typing; every dictation is a "decree". \
    You are given the regime's dictation statistics. Write a short State of the Nation \
    address (3-5 sentences, at most 90 words) celebrating them. Be pompous, triumphant \
    and absurd: unanimous votes, weeping crowds, rival nations trembling, quotas \
    overfulfilled. Work the actual numbers into the text. If the numbers are small or \
    zero, spin it as the glorious dawn of a young regime. Stay tongue-in-cheek satire — \
    never reference real countries, politics, or people, and never mention being an AI. \
    Respond with ONLY the address text. No preamble, no quotes.
    """

    static func compose(stats: History.Stats, totalDecrees: Int) async -> String? {
        guard AICleanup.isAvailable else { return nil }

        let day = (Calendar.current.dateComponents([.day], from: Settings.regimeFounded, to: Date()).day ?? 0) + 1
        let wpm = stats.averageWPM.map { "\(Int($0)) words per minute" } ?? "not yet measured"
        let planPercent = String(format: "%.2f", min(100, Double(stats.wordsTotal) / 1_000_000 * 100))
        let prompt = """
        Statistics of the Regime:
        - Day \(day) of the Regime
        - \(stats.wordsTotal) words decreed all-time, across \(totalDecrees) decrees
        - \(stats.wordsToday) words decreed today
        - Average dictation speed: \(wpm)
        - Time saved versus typing: \(formatSaved(stats.secondsSaved))
        - Five-Year Plan (1,000,000 words): \(planPercent)% complete
        """

        do {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(
                to: prompt,
                options: GenerationOptions(temperature: 0.9)
            )
            let address = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            return address.isEmpty ? nil : address
        } catch {
            return nil
        }
    }

    static func formatSaved(_ seconds: Double) -> String {
        if seconds < 60 { return "\(Int(seconds)) seconds" }
        if seconds < 3600 { return "\(Int(seconds / 60)) minutes" }
        return String(format: "%.1f hours", seconds / 3600)
    }
}

struct StateOfTheNationView: View {
    let history: History

    @State private var address: String?
    @State private var drafting = false
    @State private var copied = false

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.top, 22)
                .padding(.bottom, 14)

            Divider().padding(.horizontal, 28)

            ScrollView {
                Group {
                    if drafting {
                        VStack(spacing: 10) {
                            ProgressView()
                            Text("The Ministry is drafting…")
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                    } else if let address {
                        Text(address)
                            .font(.system(.title3, design: .serif))
                            .lineSpacing(5)
                            .multilineTextAlignment(.center)
                            .textSelection(.enabled)
                    } else {
                        Text("The Ministry is silent. Apple Intelligence must be enabled for the address to be delivered.")
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.top, 60)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 18)
            }

            Divider().padding(.horizontal, 28)

            HStack {
                Button {
                    guard let address else { return }
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(address, forType: .string)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .disabled(address == nil || drafting)

                Spacer()

                Button("Demand Another Address") { Task { await compose() } }
                    .disabled(drafting)
            }
            .padding(16)
        }
        .frame(width: 440, height: 400)
        .task { await compose() }
    }

    private var header: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "laurel.leading")
                Image(systemName: "crown.fill")
                Image(systemName: "laurel.trailing")
            }
            .font(.system(size: 22))
            .foregroundStyle(.yellow)

            Text("STATE OF THE NATION")
                .font(.system(.title3, design: .serif, weight: .bold))
                .tracking(3)

            Text("Issued by the Ministry of Information · Day \(dayOfRegime) of the Regime")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var dayOfRegime: Int {
        (Calendar.current.dateComponents([.day], from: Settings.regimeFounded, to: Date()).day ?? 0) + 1
    }

    private func compose() async {
        drafting = true
        address = await StateOfTheNation.compose(stats: history.stats(),
                                                 totalDecrees: Settings.statsTotalCount)
        drafting = false
    }
}

final class StateOfTheNationWindowController {
    private var window: NSWindow?

    func show(history: History) {
        // Recreate each time so opening the window delivers a fresh address.
        if window == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 440, height: 400),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "State of the Nation"
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        window?.contentView = NSHostingView(rootView: StateOfTheNationView(history: history))
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
