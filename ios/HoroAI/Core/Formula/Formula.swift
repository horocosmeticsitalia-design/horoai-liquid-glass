import Foundation

/// Un colore della miscela: tono e grammi.
/// Stessa forma che le regole del database accettano: `{tone, grams}`.
struct ColorPortion: Equatable, Hashable, Sendable {
    var tone: String
    var grams: Int
}

/// Formula colore completa, come si salva nello storico e nelle ricette.
struct Formula: Equatable, Sendable {
    var colors: [ColorPortion]
    var oxidantVol: Int
    var oxidantGrams: Int
    var minutes: Int

    /// Limiti delle regole del database.
    static let allowedVolumes = [10, 20, 30, 40]
    static let gramsRange = 1...300
    static let oxidantGramsRange = 0...500
    static let minutesRange = 1...120
    static let maxColors = 6

    /// Vero se il server la accetterà: si controlla prima di scrivere.
    var isValid: Bool {
        (1...Self.maxColors).contains(colors.count)
            && colors.allSatisfy { HairTone.isValidCode($0.tone) && Self.gramsRange.contains($0.grams) }
            && Self.allowedVolumes.contains(oxidantVol)
            && Self.oxidantGramsRange.contains(oxidantGrams)
            && Self.minutesRange.contains(minutes)
    }

    var colorGrams: Int { colors.reduce(0) { $0 + $1.grams } }

    /// "6.3 + 6.0 · 20 vol".
    var summary: String {
        let tones = colors.map(\.tone).joined(separator: " + ")
        return "\(tones) · \(oxidantVol) vol"
    }
}

/// Ricetta salvata dal salone, da riusare in una nuova formula.
struct Recipe: Identifiable, Equatable, Sendable {
    let id: String
    var name: String
    var formula: Formula
    var notes: String?
    var createdAt: Date?

    static let nameRange = 1...60

    /// Nome pulito e accettabile dalle regole, oppure nil.
    static func normalizedName(_ raw: String) -> String? {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return nameRange.contains(name.count) ? name : nil
    }
}

/// Livello del tono: la parte prima del punto ("6.3" → 6).
enum ToneLevel {
    static func of(_ code: String) -> Int? {
        guard HairTone.isValidCode(code), let head = code.split(separator: ".").first else { return nil }
        return Int(head)
    }
}

/// Percentuale di capelli bianchi scelta nel secondo passo.
enum GreyCoverage: Int, CaseIterable, Identifiable, Sendable {
    case none = 0
    case quarter = 25
    case half = 50
    case most = 75

    var id: Int { rawValue }
    var title: String { "\(rawValue)%" }
    /// Dal 50% serve metà base naturale e più tempo.
    var needsNaturalBase: Bool { rawValue >= 50 }
}

/// Proposta di partenza calcolata con regole fisse da colorista,
/// la stessa logica della grafica approvata. Non è intelligenza artificiale:
/// la colorista la verifica sulla linea che usa prima di miscelare.
struct FormulaProposal: Equatable, Sendable {
    static let colorGramsRange = 20...90
    static let colorGramsStep = 5
    static let defaultColorGrams = 40
    /// Rapporto colore : ossidante = 1 : 1,5.
    static let oxidantRatio = 1.5

    let baseTone: String
    let targetTone: String
    let grey: GreyCoverage
    let colorGrams: Int
    /// Percentuale di salute delle punte, se c'è un'analisi.
    let endsHealth: Int?

    init(baseTone: String, targetTone: String, grey: GreyCoverage, colorGrams: Int = defaultColorGrams, endsHealth: Int?) {
        self.baseTone = baseTone
        self.targetTone = targetTone
        self.grey = grey
        self.colorGrams = min(max(colorGrams, Self.colorGramsRange.lowerBound), Self.colorGramsRange.upperBound)
        self.endsHealth = endsHealth
    }

    /// Toni di schiaritura: positivo schiarisce, negativo scurisce.
    var lift: Int {
        guard let target = ToneLevel.of(targetTone), let base = ToneLevel.of(baseTone) else { return 0 }
        return target - base
    }

    /// Base naturale del livello di arrivo, per coprire i bianchi ("7.3" → "7.0").
    var naturalBase: String? {
        guard grey.needsNaturalBase, let level = ToneLevel.of(targetTone) else { return nil }
        let code = "\(level).0"
        return code == targetTone ? nil : code
    }

    var colors: [ColorPortion] {
        guard let naturalBase else { return [ColorPortion(tone: targetTone, grams: colorGrams)] }
        let half = colorGrams / 2
        return [
            ColorPortion(tone: targetTone, grams: colorGrams - half),
            ColorPortion(tone: naturalBase, grams: half),
        ]
    }

    var oxidantVol: Int {
        switch lift {
        case ..<0: 10
        case 0, 1: 20
        case 2: 30
        default: 40
        }
    }

    var oxidantGrams: Int {
        Int((Double(colorGrams) * Self.oxidantRatio).rounded())
    }

    var minutes: Int { grey.needsNaturalBase ? 40 : 30 }

    var formula: Formula {
        Formula(colors: colors, oxidantVol: oxidantVol, oxidantGrams: oxidantGrams, minutes: minutes)
    }

    var isToneOnTone: Bool { targetTone == baseTone }

    /// "Tono su tono 6.3" oppure "Da 6.3 a 8.3".
    var title: String {
        isToneOnTone
            ? String(localized: "Tono su tono \(targetTone)")
            : String(localized: "Da \(baseTone) a \(targetTone)")
    }

    /// Riga sotto l'ossidante.
    var oxidantDetail: String {
        switch lift {
        case ..<0: String(localized: "Solo deposito di colore")
        case 0: String(localized: "Tono su tono")
        case 1: String(localized: "Schiarisce di 1 tono")
        default: String(localized: "Schiarisce di \(lift) toni")
        }
    }

    var minutesDetail: String {
        grey.needsNaturalBase
            ? String(localized: "5 minuti in più per i bianchi")
            : String(localized: "Dall'applicazione completa")
    }

    /// Consiglio sotto la proposta.
    var tip: String {
        if lift >= 3 {
            return String(localized: "Oltre 2 toni di schiaritura: valuta di arrivarci in più sedute.")
        }
        if let endsHealth, endsHealth < 60 {
            return String(localized: "Punte al \(endsHealth)%: applica sulle punte solo negli ultimi 10 minuti.")
        }
        return String(localized: "Capello in salute: puoi lavorare in un'unica seduta.")
    }

    /// Tipo di servizio da registrare nello storico.
    var serviceType: ServiceType { isToneOnTone ? .touchUp : .color }
}
