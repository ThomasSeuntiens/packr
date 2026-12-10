import SwiftUI

/// Packr-huisstijl: diep zwart, glazen kaarten, oranje alleen als accent.
enum Packr {
    static let orange = Color(red: 1.0, green: 0.45, blue: 0.0)
    static let danger = Color(red: 1.0, green: 0.23, blue: 0.19)
    static let success = Color(red: 0.2, green: 0.78, blue: 0.35)

    static let corner: CGFloat = 24
    static let smallCorner: CGFloat = 16

    /// Achtergrond: puur zwart in donker, zacht wit in licht.
    static func background(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.02, green: 0.02, blue: 0.03) : Color(red: 0.96, green: 0.96, blue: 0.97)
    }
}

/// Glazen kaart met materiaal, subtiele rand en grote afronding.
struct GlassCard: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var padding: CGFloat = 16
    var corner: CGFloat = Packr.corner

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .fill(scheme == .dark ? Color.white.opacity(0.04) : Color.white.opacity(0.5))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .strokeBorder(
                                LinearGradient(colors: [Color.white.opacity(scheme == .dark ? 0.18 : 0.7),
                                                        Color.white.opacity(scheme == .dark ? 0.03 : 0.2)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(scheme == .dark ? 0.5 : 0.08), radius: 16, y: 8)
            }
    }
}

extension View {
    func glassCard(padding: CGFloat = 16, corner: CGFloat = Packr.corner) -> some View {
        modifier(GlassCard(padding: padding, corner: corner))
    }

    /// Volledig scherm-achtergrond met een subtiele oranje gloed.
    func packrBackground() -> some View {
        modifier(PackrBackground())
    }
}

struct PackrBackground: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    @AppStorage("theme") private var theme = PackrTheme.deepBlack.rawValue

    func body(content: Content) -> some View {
        content.background {
            ZStack {
                (PackrTheme(rawValue: theme) ?? .deepBlack).background(scheme)
                RadialGradient(colors: [Packr.orange.opacity(scheme == .dark ? 0.16 : 0.08), .clear],
                               center: .topTrailing, startRadius: 10, endRadius: 420)
            }
            .ignoresSafeArea()
        }
    }
}

/// Pro-thema's: andere ondergrond, oranje blijft het enige accent.
enum PackrTheme: String, CaseIterable, Identifiable {
    case deepBlack, graphite, midnight
    var id: String { rawValue }
    var title: String { switch self { case .deepBlack: "Diep zwart"; case .graphite: "Grafiet"; case .midnight: "Middernacht" } }
    func background(_ scheme: ColorScheme) -> Color {
        switch (self, scheme) {
        case (.deepBlack, _): Packr.background(scheme)
        case (.graphite, .dark): Color(red: 0.09, green: 0.09, blue: 0.10)
        case (.graphite, _): Color(red: 0.92, green: 0.92, blue: 0.93)
        case (.midnight, .dark): Color(red: 0.02, green: 0.04, blue: 0.09)
        case (.midnight, _): Color(red: 0.94, green: 0.95, blue: 0.98)
        }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Capsule().fill(Packr.orange))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

struct Chip: View {
    let title: String
    var systemImage: String? = nil
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title)
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 14).padding(.vertical, 9)
            .foregroundStyle(selected ? Color.white : Color.primary)
            .background(Capsule().fill(selected ? AnyShapeStyle(Packr.orange) : AnyShapeStyle(.ultraThinMaterial)))
            .overlay(Capsule().strokeBorder(Color.primary.opacity(selected ? 0 : 0.12)))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Voortgangsbalk; oranje accent, rood bij overschrijding.
struct ProgressBar: View {
    let value: Double
    var tint: Color = Packr.orange
    var height: CGFloat = 10

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.1))
                Capsule().fill(tint)
                    .frame(width: max(height, geo.size.width * min(max(value, 0), 1)))
                    .animation(.spring(duration: 0.4), value: value)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityValue("\(Int(min(max(value, 0), 1) * 100)) procent")
    }
}
