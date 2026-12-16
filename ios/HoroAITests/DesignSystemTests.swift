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

    private func luminance(_ rgb: HexRGB) -> Double {
        func channel(_ value: Double) -> Double {
            value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(rgb.red) + 0.7152 * channel(rgb.green) + 0.0722 * channel(rgb.blue)
    }
}
