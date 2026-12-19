import Foundation
import Testing
import UIKit
@testable import HoroAI

struct DesignSystemTests {
    @Test func hexIsReadAsRGB() {
        let gold = HexRGB(0xC9A24B)
        #expect(gold == HexRGB(0xC9A24B))
        #expect(abs(gold.red - 201.0 / 255) < 0.0001)
        #expect(abs(gold.green - 162.0 / 255) < 0.0001)
        #expect(abs(gold.blue - 75.0 / 255) < 0.0001)
    }

    @Test func inkOnPageHasEnoughContrast() {
        #expect(contrast(0x16140F, on: 0xF3F1EC) >= 4.5)
        #expect(contrast(0x5A554C, on: 0xF3F1EC) >= 4.5)
        #expect(contrast(0x82672E, on: 0xF3F1EC) >= 4.5)
        #expect(contrast(0x16140F, on: 0xC9A24B) >= 4.5)
    }

    /// Etichette di stato della formula applicata: testo sul fondo dell'etichetta, sopra la pagina.
    @Test func applicationStatusPillsHaveEnoughContrast() {
        #expect(contrast(0x5A554C, on: blend(0x16140F, opacity: 0.07, over: 0xF3F1EC)) >= 4.5, "Non confermata")
        #expect(contrast(0x176E3C, on: blend(0x22A05A, opacity: 0.12, over: 0xF3F1EC)) >= 4.5, "Applicata")
        #expect(contrast(0x82672E, on: 0xFAF7EF) >= 4.5, "Modificata")
        #expect(contrast(0x8F5400, on: blend(0xE39B1B, opacity: 0.16, over: 0xF3F1EC)) >= 4.5, "Da completare")
        // Nello storico l'etichetta è senza fondo, direttamente sulla pagina.
        for text: UInt32 in [0x5A554C, 0x176E3C, 0x82672E, 0x8F5400] {
            #expect(contrast(text, on: 0xF3F1EC) >= 4.5)
        }
    }

    @Test func bundledFontsAreAvailable() {
        HoroFont.registerBundledFonts()
        let names = [
            HoroFont.Tight.medium, HoroFont.Tight.semibold, HoroFont.Tight.bold,
            HoroFont.Sans.regular, HoroFont.Sans.medium, HoroFont.Sans.semibold, HoroFont.Sans.bold,
        ]
        for name in names {
            #expect(UIFont(name: name, size: 12) != nil, "Manca il font \(name)")
        }
    }

    @Test func touchTargetsAreAtLeast44Points() {
        #expect(HoroSize.touchMin >= 44)
        #expect(HoroSize.control >= 44)
    }

    /// Rapporto di contrasto WCAG tra due colori.
    private func contrast(_ foreground: UInt32, on background: UInt32) -> Double {
        let first = luminance(HexRGB(foreground))
        let second = luminance(HexRGB(background))
        return (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }

    /// Un colore trasparente appoggiato su un fondo pieno.
    private func blend(_ color: UInt32, opacity: Double, over background: UInt32) -> UInt32 {
        func channel(_ shift: UInt32) -> UInt32 {
            let top = Double((color >> shift) & 0xFF)
            let bottom = Double((background >> shift) & 0xFF)
            return UInt32((top * opacity + bottom * (1 - opacity)).rounded()) << shift
        }
        return channel(16) | channel(8) | channel(0)
    }

    private func luminance(_ rgb: HexRGB) -> Double {
        func channel(_ value: Double) -> Double {
            value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(rgb.red) + 0.7152 * channel(rgb.green) + 0.0722 * channel(rgb.blue)
    }
}
