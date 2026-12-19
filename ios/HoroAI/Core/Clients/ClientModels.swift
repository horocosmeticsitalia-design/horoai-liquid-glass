import Foundation

/// Salute del capello per zona, in percentuale (0–100).
struct HairHealth: Equatable, Sendable {
    var roots: Int
    var lengths: Int
    var ends: Int

    /// Media delle tre zone, arrotondata.
    var score: Int {
        Int((Double(roots + lengths + ends) / 3).rounded())
    }

    var zones: [ZoneReading] {
        [ZoneReading(zone: .roots, value: roots), ZoneReading(zone: .lengths, value: lengths), ZoneReading(zone: .ends, value: ends)]
    }

    /// Consiglio sulla zona più delicata. Regole fisse, non generate dall'AI.
    var advice: String {
        switch (HealthStatus(value: ends), HealthStatus(value: lengths), HealthStatus(value: roots)) {
        case (_, .damaged, _):
            String(localized: "Lunghezze danneggiate: schiarisci in più sedute e applica sulle lunghezze solo alla fine.")
        case (.damaged, _, _):
            String(localized: "Punte danneggiate: proteggi le punte e riduci la posa sulle lunghezze.")
        case (_, _, .damaged), (_, _, .sensitized):
            String(localized: "Cute e radici delicate: valuta un ossidante più basso sulle radici.")
        case (_, .sensitized, _):
            String(localized: "Lunghezze sensibilizzate: riduci la posa sulle lunghezze.")
        case (.sensitized, _, _):
            String(localized: "Punte sensibilizzate: proponi un trattamento dopo il colore.")
        default:
            String(localized: "Capello in salute: puoi lavorare in un'unica seduta.")
        }
    }
}

/// Valore di una zona, per le legende.
struct ZoneReading: Identifiable, Equatable, Sendable {
    let zone: HairZone
    let value: Int
    var id: HairZone { zone }
}

enum HairZone: CaseIterable, Sendable {
    case roots
    case lengths
    case ends

    var title: String {
        switch self {
        case .roots: String(localized: "Radici")
        case .lengths: String(localized: "Lunghezze")
        case .ends: String(localized: "Punte")
        }
    }
}

/// Stato di salute a tre livelli, come nella grafica: sano da 70, sensibilizzato da 45.
enum HealthStatus: Sendable {
    case healthy
    case sensitized
    case damaged

    init(value: Int) {
        switch value {
        case 70...: self = .healthy
        case 45...: self = .sensitized
        default: self = .damaged
        }
    }

    var title: String {
        switch self {
        case .healthy: String(localized: "Sano")
        case .sensitized: String(localized: "Sensibilizzato")
        case .damaged: String(localized: "Danneggiato")
        }
    }
}

/// Consensi della cliente. Senza consenso al trattamento dei dati la scheda non si crea.
struct ClientConsents: Equatable, Sendable {
    var data: Bool
    var photos: Bool
}

/// Scheda cliente come la legge l'app.
struct Client: Identifiable, Equatable, Sendable {
    let id: String
    var firstName: String
    var lastName: String
    var tone: String
    var health: HairHealth?
    var consents: ClientConsents
    var phone: String?
    var notes: String?
    var lastServiceAt: Date?
    var recall: Bool
    var createdAt: Date?

    var fullName: String {
        "\(firstName) \(lastName)"
    }

    /// Iniziali per l'avatar: "Giulia Rinaldi" → "GR".
    var initials: String {
        let first = firstName.first.map(String.init) ?? ""
        let last = lastName.split(separator: " ").last?.first.map(String.init) ?? ""
        return (first + last).uppercased()
    }

    func hadServiceToday(now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard let lastServiceAt else { return false }
        return calendar.isDate(lastServiceAt, inSameDayAs: now)
    }
}

/// Dati di una scheda nuova, scritti nel modulo "Nuovo cliente".
struct ClientDraft: Equatable, Sendable {
    var fullName = ""
    var phone = ""
    var tone = HairTone.defaultCode
    var dataConsent = false
    var photoConsent = false
    var notes = ""
}

/// Un servizio dello storico.
struct ServiceRecord: Identifiable, Equatable, Sendable {
    let id: String
    var type: ServiceType
    var date: Date
    var colors: [String]
    /// Grammi di ogni colore, nello stesso ordine di `colors`, come sono stati registrati.
    /// Vuoto, o nil per un colore, quando lo storico non li ha (servizi vecchi): mai stimati.
    var colorGrams: [Int?] = []
    var oxidantVol: Int
    /// Grammi di ossidante registrati, se ci sono.
    var oxidantGrams: Int?
    var minutes: Int
    var outcome: String?
    var notes: String?
    /// Chi ha preparato la formula prevista (A1).
    var createdBy: String?
    /// Com'è stata applicata la formula prevista. Nil finché nessuno lo conferma:
    /// i servizi vecchi restano così, senza informazioni inventate.
    var application: FormulaApplication?

    /// Riga della formula con i grammi registrati: "6.3 (20 g) + 6.0 (20 g) · 20 vol (60 g)".
    /// Dove i grammi mancano compare solo il resto: "6.3 + 6.0 · 20 vol".
    var formulaSummary: String {
        let tones = colors.enumerated().map { index, tone in
            guard index < colorGrams.count, let grams = colorGrams[index] else { return tone }
            return "\(tone) (\(grams) g)"
        }
        .joined(separator: " + ")
        let oxidant = oxidantGrams.map { "\(oxidantVol) vol (\($0) g)" } ?? "\(oxidantVol) vol"
        return tones.isEmpty ? oxidant : "\(tones) · \(oxidant)"
    }
}

/// Un servizio visto da Andamento: quando, per chi e con quali toni. Niente note.
struct ServiceActivity: Identifiable, Equatable, Sendable {
    let id: String
    let clientID: String
    let date: Date
    let tones: [String]
}

enum ServiceType: String, CaseIterable, Sendable {
    case touchUp = "ritocco"
    case color = "colore"
    case bleach = "decolorazione"
    case gloss = "gloss"
    case lightening = "schiaritura"
    case treatment = "trattamento"
    case other = "altro"

    var title: String {
        switch self {
        case .touchUp: String(localized: "Ritocco radici")
        case .color: String(localized: "Colore completo")
        case .bleach: String(localized: "Decolorazione")
        case .gloss: String(localized: "Gloss")
        case .lightening: String(localized: "Schiaritura")
        case .treatment: String(localized: "Trattamento")
        case .other: String(localized: "Altro servizio")
        }
    }
}

/// Errori dei dati del salone, con messaggi da mostrare.
enum DataError: Error, Equatable {
    case network
    case permissionDenied
    case invalidData
    case unknown

    var message: String {
        switch self {
        case .network:
            String(localized: "Connessione assente. Le modifiche partono appena torna la rete.")
        case .permissionDenied:
            String(localized: "Non hai il permesso per questa operazione.")
        case .invalidData:
            String(localized: "Alcuni dati non sono validi. Controlla i campi e riprova.")
        case .unknown:
            String(localized: "Qualcosa non ha funzionato. Riprova tra poco.")
        }
    }
}
