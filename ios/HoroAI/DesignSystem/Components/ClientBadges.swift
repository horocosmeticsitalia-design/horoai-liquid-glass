import SwiftUI

/// Avatar rotondo con le iniziali. Il colore di fondo dipende dalla scheda, non dal nome.
struct ClientAvatar: View {
    let initials: String
    let seed: String
    var size: CGFloat = HoroSize.avatar

    var body: some View {
        Text(initials)
            .font(size > 60 ? HoroFont.avatarLarge : HoroFont.bodyStrong)
            .foregroundStyle(HoroColor.ink)
            .frame(width: size, height: size)
            .background(Self.fill(for: seed), in: .circle)
            .accessibilityHidden(true)
    }

    static func fill(for seed: String) -> Color {
        let sum = seed.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return HoroColor.avatarFills[sum % HoroColor.avatarFills.count]
    }
}

/// Campione rotondo del tono, con la luce in alto a sinistra come nella grafica.
struct ToneSwatch: View {
    let code: String
    var size: CGFloat = 26

    var body: some View {
        let tone = HairTone.swatch(for: code)
        Circle()
            .fill(
                RadialGradient(
                    colors: [Color(hex: tone.light), Color(hex: tone.dark)],
                    center: UnitPoint(x: 0.32, y: 0.30),
                    startRadius: 0,
                    endRadius: size * 0.75
                )
            )
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Pillola di stato: sano, sensibilizzato, danneggiato.
struct HealthStatusPill: View {
    let status: HealthStatus

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(status.dot)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(status.title)
                .font(HoroFont.bodyStrong)
        }
        .foregroundStyle(status.text)
        .padding(.vertical, 6)
        .padding(.horizontal, 14)
        .background(status.fill, in: .capsule)
    }
}

/// Consiglio con la scintilla dorata, su fondo oro chiaro.
struct HoroTip: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "sparkle")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(HoroColor.goldIcon)
                .padding(.top, 1)
                .accessibilityHidden(true)
            Text(text)
                .font(HoroFont.bodySmall)
                .foregroundStyle(HoroColor.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, HoroSpacing.m)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(HoroColor.goldTint, in: .rect(cornerRadius: HoroRadius.tip))
    }
}

extension HealthStatus {
    var dot: Color {
        switch self {
        case .healthy: HoroColor.statusGood
        case .sensitized: HoroColor.statusWarn
        case .damaged: HoroColor.statusBad
        }
    }

    var text: Color {
        switch self {
        case .healthy: HoroColor.statusGoodText
        case .sensitized: HoroColor.statusWarnText
        case .damaged: HoroColor.statusBadText
        }
    }

    var fill: Color {
        switch self {
        case .healthy: HoroColor.statusGood.opacity(0.12)
        case .sensitized: HoroColor.statusWarn.opacity(0.16)
        case .damaged: HoroColor.statusBad.opacity(0.12)
        }
    }
}

#Preview {
    VStack(spacing: HoroSpacing.l) {
        HStack {
            ClientAvatar(initials: "GR", seed: "giulia")
            ToneSwatch(code: "6.3")
            HealthStatusPill(status: .sensitized)
        }
        HoroTip(text: "Punte sensibilizzate: proponi un trattamento dopo il colore.")
    }
    .padding()
    .background(HoroColor.page)
}
