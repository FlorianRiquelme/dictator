import AppKit
import SwiftUI

struct HistoryView: View {
    @ObservedObject var history: History
    @State private var query = ""

    private var filtered: [History.Item] {
        guard !query.isEmpty else { return history.items }
        return history.items.filter {
            $0.text.localizedCaseInsensitiveContains(query)
                || ($0.raw?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            statsHeader
            Divider()

            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search the archives", text: $query)
                    .textFieldStyle(.plain)
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(10)

            Divider()

            if filtered.isEmpty {
                Spacer()
                VStack(spacing: 14) {
                    if query.isEmpty {
                        StampText(text: "No decrees on record")
                        Text("Hold your shortcut anywhere and address the nation.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 24))
                            .foregroundStyle(.tertiary)
                        Text("No record of that. It never happened.")
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            } else {
                List(filtered) { item in
                    HistoryRow(item: item)
                        .listRowSeparator(.visible)
                        .listRowBackground(Color.clear)
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
            }

            Divider()
            HStack {
                Spacer()
                Button("Rewrite History") { history.clear() }
                    .disabled(history.items.isEmpty)
            }
            .padding(10)
        }
        .background(Palette.surface)
        .tint(Palette.oxblood)
    }

    private var statsHeader: some View {
        let stats = history.stats()
        return VStack(spacing: 10) {
            SectionSeal(text: "State of the Union")
            HStack(spacing: 0) {
                statTile(value: "\(stats.wordsToday)", label: "Decreed today")
                statTile(value: "\(stats.wordsTotal)", label: "Decreed all-time")
                statTile(value: stats.averageWPM.map { "\(Int($0))" } ?? "–", label: "Words / min")
                statTile(value: Self.formatSaved(stats.secondsSaved), label: "Toil avoided")
            }
            fiveYearPlan(wordsTotal: stats.wordsTotal)
        }
        .padding(.vertical, 14)
    }

    private func fiveYearPlan(wordsTotal: Int) -> some View {
        let goal = 1_000_000
        let fraction = min(1, Double(wordsTotal) / Double(goal))
        return VStack(spacing: 3) {
            ProgressView(value: fraction)
                .controlSize(.small)
            Text(wordsTotal >= goal
                 ? "Five-Year Plan fulfilled ahead of schedule. A new plan will be announced."
                 : "Five-Year Plan: \(String(format: "%.2f", fraction * 100))% of 1,000,000 words decreed")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
    }

    private func statTile(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 20, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(Palette.oxblood)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    /// Estimated time saved vs. typing, formatted compactly ("18 min", "2.3 h").
    private static func formatSaved(_ seconds: Double) -> String {
        if seconds < 60 { return "\(Int(seconds)) s" }
        if seconds < 3600 { return "\(Int(seconds / 60)) min" }
        return String(format: "%.1f h", seconds / 3600)
    }
}

private struct HistoryRow: View {
    let item: History.Item
    @State private var hovering = false
    @State private var showRaw = false
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(item.date, format: .dateTime.day().month().hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let duration = item.duration {
                    Text("· \(Int(duration.rounded())) s · \(item.wordCount) words")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                Spacer()
                // Always in the layout (opacity-only toggle): inserting the button
                // on hover changes row height mid-hover, which can feed AppKit's
                // update-constraints loop guard until it trips and crashes.
                Button {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(item.text, forType: .string)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
                } label: {
                    Label(copied ? "Copied" : "Copy",
                          systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .opacity(hovering || copied ? 1 : 0)
            }
            Text(item.text)
                .textSelection(.enabled)

            // Raw whisper output, when the cleanup pass actually changed something —
            // useful for tuning the dictionary and judging the AI pass.
            if let raw = item.raw, raw != item.text {
                Button {
                    showRaw.toggle()
                } label: {
                    Label(showRaw ? "Hide raw transcript" : "Show raw transcript",
                          systemImage: showRaw ? "chevron.down" : "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                if showRaw {
                    Text(raw)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                }
            }
        }
        .padding(.vertical, 4)
        .onHover { hovering = $0 }
    }
}

final class HistoryWindowController {
    private var window: NSWindow?

    func show(history: History) {
        if window == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 540, height: 560),
                styleMask: [.titled, .closable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.title = "State Archives"
            let hostingView = NSHostingView(rootView: HistoryView(history: history))
            // Don't let SwiftUI drive the window size via constraints — in a
            // user-resizable window that feeds back into layout until AppKit's
            // loop guard throws. The user controls the size; we only set minimums.
            hostingView.sizingOptions = []
            window.contentView = hostingView
            window.contentMinSize = NSSize(width: 460, height: 380)
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
