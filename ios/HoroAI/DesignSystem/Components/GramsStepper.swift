import SwiftUI

/// Grammi a passi fissi, con i pulsanti meno e più in vetro.
/// Di partenza è la quantità di colore della proposta (20–90 g, passi di 5 g);
/// la variante della formula applicata lo usa per ogni colore e per l'ossidante.
struct GramsStepper: View {
    @Binding var grams: Int
    /// Testo a sinistra dei pulsanti. Nil quando la riga ha già il suo titolo.
    var title: String? = String(localized: "Quantità di colore")
    /// Come VoiceOver chiama il controllo.
    var accessibilityName = String(localized: "Quantità di colore")
    var lessLabel = String(localized: "Meno colore")
    var moreLabel = String(localized: "Più colore")
    var range = FormulaProposal.colorGramsRange
    var step = FormulaProposal.colorGramsStep

    var body: some View {
        HStack(spacing: HoroSpacing.m) {
            if let title {
                Text(title)
                    .font(HoroFont.bodySmall)
                    .foregroundStyle(HoroColor.ink2)
                Spacer()
            }
            stepButton(lessLabel, systemImage: "minus", enabled: grams > range.lowerBound) {
                grams = max(range.lowerBound, grams - step)
            }
            Text(verbatim: "\(grams) g")
                .font(HoroFont.bodyStrong)
                .monospacedDigit()
                .frame(minWidth: 44)
            stepButton(moreLabel, systemImage: "plus", enabled: grams < range.upperBound) {
                grams = min(range.upperBound, grams + step)
            }
        }
        .sensoryFeedback(.selection, trigger: grams)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityName)
        .accessibilityValue(String(localized: "\(grams) grammi"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: grams = min(range.upperBound, grams + step)
            case .decrement: grams = max(range.lowerBound, grams - step)
            @unknown default: break
            }
        }
    }

    private func stepButton(_ label: String, systemImage: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(label, systemImage: systemImage, action: action)
            .labelStyle(.iconOnly)
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(HoroColor.ink)
            .frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
            .glassEffect(.regular.interactive(), in: .circle)
            .disabled(!enabled)
            .opacity(enabled ? 1 : 0.4)
    }
}

#Preview {
    @Previewable @State var grams = 40
    GramsStepper(grams: $grams)
        .padding()
        .background(HoroColor.page)
}
