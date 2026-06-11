import AppKit
import SwiftUI

// Dictator design system — Soviet Constructivist agitprop.
// The user is the Dictator; the chrome is the grovelling apparatus.
// Full visual contract lives in DESIGN.md. Committed palette: oxblood carries
// identity, ink-on-paper carries text, one stroke of imperial gold marks ceremony.
// Surfaces adapt to the system appearance: bone paper in light, charcoal
// newsprint in dark. The accents brighten in dark so they hold on charcoal.

/// Resolves to the light or dark triple based on the rendering appearance.
private func adaptive(light: (Double, Double, Double), dark: (Double, Double, Double)) -> Color {
    Color(nsColor: NSColor(name: nil) { appearance in
        let triple = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        return NSColor(srgbRed: triple.0, green: triple.1, blue: triple.2, alpha: 1)
    })
}

/// The committed palette (sRGB, matching the OKLCH values documented in DESIGN.md).
enum Palette {
    /// Window/paper surface: bone in light, charcoal newsprint in dark.
    static let surface = adaptive(light: (0.96, 0.95, 0.92), dark: (0.12, 0.11, 0.10))
    /// Panels, list rows, secondary fills.
    static let panel = adaptive(light: (0.91, 0.89, 0.84), dark: (0.17, 0.16, 0.15))
    /// Primary text — the ink you write with.
    static let ink = adaptive(light: (0.13, 0.12, 0.11), dark: (0.93, 0.91, 0.85))
    /// Secondary text.
    static let inkSoft = adaptive(light: (0.36, 0.34, 0.32), dark: (0.64, 0.62, 0.57))
    /// Brand / primary accent. Brightened in dark to hold on charcoal.
    static let oxblood = adaptive(light: (0.60, 0.12, 0.12), dark: (0.80, 0.20, 0.17))
    /// Alert / destructive / on-dark recording tint.
    static let oxbloodBright = adaptive(light: (0.74, 0.15, 0.13), dark: (0.88, 0.26, 0.20))
    /// Ceremony / success. Slightly brighter in dark.
    static let gold = adaptive(light: (0.85, 0.68, 0.21), dark: (0.90, 0.74, 0.30))
    /// Text/icons on an oxblood fill — always light, both schemes.
    static let onAccent = Color(red: 0.97, green: 0.96, blue: 0.93)
    /// Dark translucent indicator surface (constant).
    static let pillInk = Color(red: 0.10, green: 0.09, blue: 0.08)
}

/// Spacing scale (pt). Vary for rhythm: sections breathe at lg/xl, rows pack at sm/md.
enum Spacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

extension Font {
    /// Window titles, hero. Heavy compressed caps.
    static let banner = Font.system(size: 22, weight: .heavy).width(.compressed)
    /// Section headers, primary button labels. Bold condensed caps.
    static let decree = Font.system(size: 15, weight: .bold).width(.condensed)
    /// Numbers, stats, durations — reads like a five-year-plan quota.
    static let ledger = Font.system(size: 13, weight: .semibold, design: .monospaced)
}

extension View {
    /// Heavy compressed uppercase. Window titles and hero text.
    func bannerText(_ color: Color = Palette.ink) -> some View {
        font(.banner).textCase(.uppercase).tracking(0.5).foregroundStyle(color)
    }

    /// Bold condensed uppercase. Section headers and decree labels.
    func decreeText(_ color: Color = Palette.oxblood) -> some View {
        font(.decree).textCase(.uppercase).tracking(0.4).foregroundStyle(color)
    }
}

/// Section header: a star ornament, a condensed-caps title, and a full-width
/// oxblood rule. A banner, never a side-stripe border.
struct BannerHeader: View {
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: 6) {
                Image(systemName: "star.fill")
                    .font(.system(size: 8))
                    .foregroundStyle(Palette.oxblood)
                Text(title).decreeText()
            }
            Rectangle()
                .fill(Palette.oxblood)
                .frame(height: 1.5)
        }
        .padding(.bottom, Spacing.xs)
    }
}

/// The ceremony unit: gold laurels framing condensed-caps text. Reused for
/// success flashes, the History stats header, and approved states.
struct SectionSeal: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "laurel.leading")
                .font(.system(size: 14, weight: .semibold))
            Text(text)
                .font(.decree)
                .textCase(.uppercase)
                .tracking(0.5)
            Image(systemName: "laurel.trailing")
                .font(.system(size: 14, weight: .semibold))
        }
        .foregroundStyle(Palette.gold)
    }
}

/// Angled rubber-stamp text for transient success and empty states.
struct StampText: View {
    let text: String
    var color: Color = Palette.oxblood

    var body: some View {
        Text(text)
            .font(.banner)
            .textCase(.uppercase)
            .tracking(1)
            .foregroundStyle(color)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.xs)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(color, lineWidth: 2.5)
            )
            .rotationEffect(.degrees(-8))
    }
}

/// Primary action: oxblood fill, bone caps label, hard 4pt corners. Pressed
/// state darkens. Pass `destructive` for the brighter alert red.
struct DecreeButtonStyle: ButtonStyle {
    var destructive = false

    func makeBody(configuration: Configuration) -> some View {
        Label(configuration: configuration, destructive: destructive)
    }

    // ButtonStyle can't read @Environment directly, so an inner view does it —
    // this is how a disabled decree dims instead of looking falsely active.
    private struct Label: View {
        let configuration: Configuration
        let destructive: Bool
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.decree)
                .textCase(.uppercase)
                .tracking(0.4)
                .foregroundStyle(Palette.onAccent)
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
                .background(destructive ? Palette.oxbloodBright : Palette.oxblood)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .brightness(configuration.isPressed ? -0.08 : 0)
                .opacity(isEnabled ? 1 : 0.4)
        }
    }
}

extension ButtonStyle where Self == DecreeButtonStyle {
    static var decree: DecreeButtonStyle { DecreeButtonStyle() }
    static var decreeDestructive: DecreeButtonStyle { DecreeButtonStyle(destructive: true) }
}
