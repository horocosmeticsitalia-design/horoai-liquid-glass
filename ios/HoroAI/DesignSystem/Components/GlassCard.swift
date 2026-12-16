import SwiftUI

/// Superficie in vetro del design system, basata sul Liquid Glass di sistema.
/// Con "Riduci trasparenza" attivo iOS la rende opaca da solo.
struct GlassCard<Content: View>: View {
    var cornerRadius: CGFloat = HoroRadius.card
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(HoroSpacing.l + 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: cornerRadius))
    }
}

#Preview {
    ZStack {
        HaloBackground()
        GlassCard {
            Text("Horo AI sta imparando il tuo stile")
                .font(HoroFont.cardTitle)
        }
        .padding()
    }
}
