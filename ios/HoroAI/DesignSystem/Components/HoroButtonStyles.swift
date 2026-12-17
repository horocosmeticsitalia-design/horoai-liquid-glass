import SwiftUI

/// Pulsante principale: oro metallico con testo ink (mai bianco, contrasto 2,4:1).
struct HoroGoldButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(HoroFont.button)
            .foregroundStyle(HoroColor.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .frame(maxWidth: .infinity, minHeight: HoroSize.control)
            .padding(.horizontal, HoroSpacing.l)
            .background(HoroColor.goldMetal, in: .capsule)
            .shadow(color: HoroColor.gold.opacity(0.38), radius: 14, y: 12)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(duration: 0.2, bounce: 0), value: configuration.isPressed)
    }
}

/// Pulsante secondario: fondo ink con testo bianco.
struct HoroInkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(HoroFont.button)
            .foregroundStyle(HoroColor.onInk)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .frame(maxWidth: .infinity, minHeight: HoroSize.control)
            .padding(.horizontal, HoroSpacing.l)
            .background(HoroColor.ink, in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(duration: 0.2, bounce: 0), value: configuration.isPressed)
    }
}

/// Pulsante in vetro: azione secondaria accanto al pulsante oro.
struct HoroGlassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(HoroFont.button)
            .foregroundStyle(HoroColor.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .frame(maxWidth: .infinity, minHeight: HoroSize.control)
            .padding(.horizontal, HoroSpacing.l)
            .glassEffect(.regular.tint(.white.opacity(0.35)).interactive(), in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(duration: 0.2, bounce: 0), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == HoroGlassButtonStyle {
    static var horoGlass: HoroGlassButtonStyle { HoroGlassButtonStyle() }
}

extension ButtonStyle where Self == HoroGoldButtonStyle {
    static var horoGold: HoroGoldButtonStyle { HoroGoldButtonStyle() }
}

extension ButtonStyle where Self == HoroInkButtonStyle {
    static var horoInk: HoroInkButtonStyle { HoroInkButtonStyle() }
}

#Preview {
    VStack(spacing: HoroSpacing.m) {
        Button("Nuova formula") {}
            .buttonStyle(.horoGold)
        Button("Avvia timer") {}
            .buttonStyle(.horoInk)
    }
    .padding()
    .background(HoroColor.page)
}
