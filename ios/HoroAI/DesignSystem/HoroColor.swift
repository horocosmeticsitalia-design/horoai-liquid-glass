import SwiftUI

/// Colori del design system "Horo AI" (vedi `docs/design/`).
/// Ogni coppia testo/fondo rispetta un contrasto di almeno 4,5:1.
enum HoroColor {
    /// Sfondo di ogni schermata.
    static let page = Color(hex: 0xF3F1EC)

    /// Titoli, testo e icone.
    static let ink = Color(hex: 0x16140F)
    /// Testo secondario, date, etichette.
    static let ink2 = Color(hex: 0x5A554C)
    /// Testo terziario (solo numeri dei giorni chiusi).
    static let ink3 = Color(hex: 0x6F695F)
    /// Testo sopra il pulsante ink.
    static let onInk = Color.white

    /// Oro Horo: riempimenti, anelli, aloni. Mai come testo.
    static let gold = Color(hex: 0xC9A24B)
    static let goldLight = Color(hex: 0xDCC38A)
    static let goldDeep = Color(hex: 0xB59142)
    /// Oro usabile come testo.
    static let goldText = Color(hex: 0x82672E)
    /// Oro per icone su fondo chiaro: la scintilla di Horo AI.
    static let goldIcon = Color(hex: 0x9F7F3A)
    /// Fondo del consiglio di Horo AI.
    static let goldTint = Color(hex: 0xFAF7EF)

    static let glowGold = Color(hex: 0xC9A24B, opacity: 0.46)
    static let glowPearl = Color(hex: 0xB0C8E4, opacity: 0.40)
    static let glowBlush = Color(hex: 0xF4B29C, opacity: 0.34)

    static let fill1 = Color(hex: 0x16140F, opacity: 0.07)
    static let fill2 = Color(hex: 0x16140F, opacity: 0.08)
    static let line = Color(hex: 0x16140F, opacity: 0.12)

    static let statusGood = Color(hex: 0x22A05A)
    static let statusGoodText = Color(hex: 0x176E3C)
    static let statusWarn = Color(hex: 0xE39B1B)
    static let statusWarnText = Color(hex: 0x8F5400)
    static let statusBad = Color(hex: 0xD9465E)
    static let statusBadText = Color(hex: 0xA8263C)

    /// Fondo delle righe dentro le liste in vetro.
    static let row = Color(hex: 0xFBFAF7, opacity: 0.97)
    /// Fondi degli avatar delle clienti, a rotazione.
    static let avatarFills: [Color] = [Color(hex: 0xF2E6CC), Color(hex: 0xD9F2EA), Color(hex: 0xFFE3D8)]

    /// Gradiente metallico del pulsante oro (135°).
    static let goldMetal = LinearGradient(
        colors: [goldLight, gold, goldDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

/// Componenti RGB di un colore scritto come 0xRRGGBB.
struct HexRGB: Equatable {
    let red: Double
    let green: Double
    let blue: Double

    init(_ hex: UInt32) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        let rgb = HexRGB(hex)
        self.init(.sRGB, red: rgb.red, green: rgb.green, blue: rgb.blue, opacity: opacity)
    }
}
