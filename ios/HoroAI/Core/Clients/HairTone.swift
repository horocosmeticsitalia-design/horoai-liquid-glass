import Foundation

/// Toni proposti nel modulo, con il campione di colore della grafica.
/// Il tono si scrive sempre come "6.3": livello, punto, riflesso.
struct HairTone: Identifiable, Equatable, Sendable {
    let code: String
    let name: String
    /// Nome breve per le tessere piccole.
    let shortName: String
    /// Colore chiaro e scuro del campione rotondo.
    let light: UInt32
    let dark: UInt32

    var id: String { code }

    static let defaultCode = "6.3"

    static let catalog: [HairTone] = [
        HairTone(code: "5.0", name: String(localized: "Castano chiaro"), shortName: String(localized: "Castano chiaro"), light: 0x8A6A52, dark: 0x3F2D22),
        HairTone(code: "5.1", name: String(localized: "Castano cenere"), shortName: String(localized: "Castano cenere"), light: 0x857369, dark: 0x4A3D38),
        HairTone(code: "6.0", name: String(localized: "Biondo scuro"), shortName: String(localized: "Biondo scuro"), light: 0xA07A58, dark: 0x5E4230),
        HairTone(code: "6.3", name: String(localized: "Biondo scuro dorato"), shortName: String(localized: "Scuro dorato"), light: 0xC08A4E, dark: 0x6E4824),
        HairTone(code: "7.0", name: String(localized: "Biondo medio"), shortName: String(localized: "Biondo medio"), light: 0xB89470, dark: 0x76563A),
        HairTone(code: "7.3", name: String(localized: "Biondo medio dorato"), shortName: String(localized: "Medio dorato"), light: 0xD4A466, dark: 0x8C6232),
        HairTone(code: "8.3", name: String(localized: "Biondo chiaro dorato"), shortName: String(localized: "Chiaro dorato"), light: 0xEBC68C, dark: 0xB5803F),
        HairTone(code: "9.03", name: String(localized: "Biondo chiarissimo naturale dorato"), shortName: String(localized: "Chiarissimo dorato"), light: 0xF5E2BF, dark: 0xCFA772),
    ]

    /// Tono del catalogo, oppure un campione neutro per toni scritti a mano.
    static func swatch(for code: String) -> HairTone {
        catalog.first { $0.code == code }
            ?? HairTone(code: code, name: code, shortName: code, light: 0xC08A4E, dark: 0x6E4824)
    }

    /// Stessa forma accettata dalle regole del database: "6.3", "9.03", "10.1".
    static func isValidCode(_ code: String) -> Bool {
        code.wholeMatch(of: /[0-9]{1,2}\.[0-9]{1,2}/) != nil
    }
}
