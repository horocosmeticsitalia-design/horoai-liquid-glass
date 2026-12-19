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

/// Stato della formula usata in una visita, con lo stesso disegno della pillola di salute.
/// Compatta (pallino e testo, senza fondo) nelle righe dello storico.
struct ApplicationStatusPill: View {
    let status: ApplicationStatus
    var isCompact = false

    var body: some View {
        HStack(spacing: isCompact ? 6 : 7) {
            Circle()
                .fill(status.dot)
                .frame(width: isCompact ? 7 : 8, height: isCompact ? 7 : 8)
                .accessibilityHidden(true)
            Text(status.title)
                .font(isCompact ? HoroFont.label : HoroFont.bodyStrong)
        }
        .foregroundStyle(status.text)
        .padding(.vertical, isCompact ? 0 : 6)
        .padding(.horizontal, isCompact ? 0 : 14)
        .background(isCompact ? Color.clear : status.fill, in: .capsule)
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

/// Non confermata in grigio, applicata in verde, modificata in oro, da completare in arancio:
/// i colori di stato del design system, con testi scuri che restano leggibili.
extension ApplicationStatus {
    var dot: Color {
        switch self {
        case .notConfirmed: HoroColor.ink3
        case .applied: HoroColor.statusGood
        case .modified: HoroColor.gold
        case .toComplete: HoroColor.statusWarn
        }
    }

    var text: Color {
        switch self {
        case .notConfirmed: HoroColor.ink2
        case .applied: HoroColor.statusGoodText
        case .modified: HoroColor.goldText
        case .toComplete: HoroColor.statusWarnText
        }
    }

    var fill: Color {
        switch self {
        case .notConfirmed: HoroColor.fill1
        case .applied: HoroColor.statusGood.opacity(0.12)
        // Oro chiaro pieno: con l'oro trasparente il testo scenderebbe sotto 4,5:1.
        case .modified: HoroColor.goldTint
        case .toComplete: HoroColor.statusWarn.opacity(0.16)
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
