import SwiftUI

/// Tre anelli aperti in basso, uno per zona (radici fuori, punte dentro),
/// con il punteggio medio al centro. Misure della grafica approvata.
struct HealthGauge: View {
    let health: HairHealth

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: Double = 0

    /// Diametro di ogni anello: radici fuori, punte dentro.
    private static func diameter(for zone: HairZone) -> CGFloat {
        switch zone {
        case .roots: 208
        case .lengths: 168
        case .ends: 128
        }
    }
    /// Gli anelli coprono tre quarti di giro, aperti in basso.
    private static let sweep = 0.75

    var body: some View {
        ZStack(alignment: .top) {
            ZStack {
                ForEach(HairZone.allCases, id: \.self) { zone in
                    let percent = value(for: zone)
                    let diameter = Self.diameter(for: zone)
                    Circle()
                        .trim(from: 0, to: Self.sweep)
                        .stroke(HoroColor.fill1, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                        .frame(width: diameter, height: diameter)
                    Circle()
                        .trim(from: 0, to: Self.sweep * Double(percent) / 100 * progress)
                        .stroke(
                            HealthStatus(value: percent).dot,
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .frame(width: diameter, height: diameter)
                }
            }
            .rotationEffect(.degrees(135))
            .frame(width: 240, height: 240)

            VStack(spacing: HoroSpacing.xxs) {
                Text("Salute")
                    .font(HoroFont.label)
                    .tracking(HoroFont.Tracking.eyebrow)
                    .textCase(.uppercase)
                    .foregroundStyle(HoroColor.ink2)
                Text(verbatim: "\(health.score)%")
                    .font(HoroFont.score)
                    .tracking(HoroFont.Tracking.score)
                    .monospacedDigit()
                    .foregroundStyle(HoroColor.ink)
            }
            .padding(.top, 82)
        }
        .frame(width: 240, height: 204, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.accessibilityText(for: health))
        .onAppear {
            if reduceMotion {
                progress = 1
            } else {
                withAnimation(.spring(duration: 0.9, bounce: 0)) { progress = 1 }
            }
        }
    }

    private func value(for zone: HairZone) -> Int {
        switch zone {
        case .roots: health.roots
        case .lengths: health.lengths
        case .ends: health.ends
        }
    }

    static func accessibilityText(for health: HairHealth) -> String {
        let status = HealthStatus(value: health.score).title.lowercased()
        return String(localized: "Salute del capello: \(health.score)%, \(status). Radici \(health.roots)%, lunghezze \(health.lengths)%, punte \(health.ends)%.")
    }
}

/// Legenda delle tre zone sotto il gauge.
struct ZoneLegend: View {
    let health: HairHealth

    var body: some View {
        HStack(spacing: HoroSpacing.s) {
            ForEach(health.zones) { item in
                VStack(spacing: HoroSpacing.xs) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(HealthStatus(value: item.value).dot)
                            .frame(width: 8, height: 8)
                        Text(item.zone.title)
                            .font(HoroFont.caption)
                            .foregroundStyle(HoroColor.ink2)
                    }
                    Text(verbatim: "\(item.value)%")
                        .font(HoroFont.zoneValue)
                        .monospacedDigit()
                        .foregroundStyle(HoroColor.ink)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Riquadro completo: gauge, stato, zone e consiglio.
struct HealthSummary: View {
    let health: HairHealth

    var body: some View {
        VStack(spacing: HoroSpacing.m) {
            HealthGauge(health: health)
            HealthStatusPill(status: HealthStatus(value: health.score))
            ZoneLegend(health: health)
            HoroTip(text: health.advice)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    ScrollView {
        HealthSummary(health: HairHealth(roots: 88, lengths: 74, ends: 55))
            .padding(18)
            .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.card))
            .padding()
    }
    .background { HaloBackground() }
}
