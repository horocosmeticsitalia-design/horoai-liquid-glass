import SwiftUI

/// Sfondo di ogni schermata: colore pagina con tre aloni (oro, perla, cipria)
/// solo nella parte alta. Le posizioni sono quelle della grafica approvata,
/// disegnata su uno schermo largo 402 punti.
struct HaloBackground: View {
    private struct Glow {
        let color: Color
        let center: CGPoint
        let radius: CGSize
    }

    private static let designWidth: CGFloat = 402
    private static let glows = [
        Glow(color: HoroColor.glowGold, center: CGPoint(x: 41, y: 200), radius: CGSize(width: 220, height: 317)),
        Glow(color: HoroColor.glowPearl, center: CGPoint(x: 382, y: 97), radius: CGSize(width: 209, height: 288)),
        Glow(color: HoroColor.glowBlush, center: CGPoint(x: 261, y: 486), radius: CGSize(width: 242, height: 274)),
    ]

    var body: some View {
        GeometryReader { proxy in
            let scale = proxy.size.width / Self.designWidth
            ZStack(alignment: .topLeading) {
                HoroColor.page
                ForEach(Self.glows.indices, id: \.self) { index in
                    let glow = Self.glows[index]
                    Rectangle()
                        .fill(
                            EllipticalGradient(
                                stops: [
                                    .init(color: glow.color, location: 0),
                                    .init(color: glow.color.opacity(0), location: 1),
                                ],
                                startRadiusFraction: 0,
                                endRadiusFraction: 0.35
                            )
                        )
                        .frame(width: glow.radius.width * 2 * scale, height: glow.radius.height * 2 * scale)
                        .position(x: glow.center.x * scale, y: glow.center.y * scale)
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

#Preview {
    HaloBackground()
}
