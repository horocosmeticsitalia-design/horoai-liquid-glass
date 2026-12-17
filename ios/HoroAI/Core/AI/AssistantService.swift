import Foundation
import os

extension Log {
    nonisolated static let ai = Logger(subsystem: "com.horocosmetics.horoai", category: "ai")
}

/// Un turno della conversazione con Horo AI.
nonisolated struct AssistantTurn: Equatable, Sendable, Codable {
    enum Role: String, Codable, Sendable {
        case user
        case assistant
    }

    let role: Role
    let text: String
}

/// Solo dati tecnici della cliente: mai nome, telefono, note o foto.
nonisolated struct AssistantContext: Equatable, Sendable, Encodable {
    var tone: String?
    var healthRoots: Int?
    var healthLengths: Int?
    var healthEnds: Int?

    init(tone: String? = nil, healthRoots: Int? = nil, healthLengths: Int? = nil, healthEnds: Int? = nil) {
        self.tone = tone
        self.healthRoots = healthRoots
        self.healthLengths = healthLengths
        self.healthEnds = healthEnds
    }

    /// Prende dalla scheda solo tono e salute. Il tono passa solo se è scritto come "6.3".
    init(client: Client) {
        self.init(
            tone: Self.isValidTone(client.tone) ? client.tone : nil,
            healthRoots: client.health?.roots,
            healthLengths: client.health?.lengths,
            healthEnds: client.health?.ends
        )
    }

    /// Stessa regola del server: livello da 1 a 10, riflesso facoltativo di una o due cifre.
    static func isValidTone(_ tone: String) -> Bool {
        tone.wholeMatch(of: /(?:[1-9]|10)(?:\.[0-9]{1,2})?/) != nil
    }
}

/// Quello che parte verso la funzione `askHoroAI`.
nonisolated struct AssistantRequest: Equatable, Sendable, Encodable {
    let salonId: String
    let message: String
    let history: [AssistantTurn]
    let context: AssistantContext?
}

nonisolated struct AssistantReply: Equatable, Sendable, Decodable {
    let reply: String
    let remainingToday: Int
}

nonisolated enum AssistantError: Error, Equatable {
    case network
    case notAllowed
    case personalData
    case invalidQuestion
    case dailyLimit
    case refused
    case unavailable
    case unknown

    var message: String {
        switch self {
        case .network:
            String(localized: "Connessione assente. Riprova quando torna la rete.")
        case .notAllowed:
            String(localized: "Non hai il permesso di usare Horo AI in questo salone.")
        case .personalData:
            String(localized: "Togli email e numeri di telefono: Horo AI riceve solo dati tecnici.")
        case .invalidQuestion:
            String(localized: "Domanda troppo lunga o non valida. Accorciala e riprova.")
        case .dailyLimit:
            String(localized: "Hai usato tutte le domande di oggi. Domani ripartono.")
        case .refused:
            String(localized: "Horo AI non può rispondere a questa domanda. Prova a chiederla in un altro modo.")
        case .unavailable:
            String(localized: "Horo AI non è disponibile in questo momento. Riprova tra poco.")
        case .unknown:
            String(localized: "Qualcosa non ha funzionato. Riprova tra poco.")
        }
    }
}

/// Collegamento con il server di Horo AI. L'app non parla mai direttamente con il fornitore AI.
protocol AssistantService: AnyObject {
    func ask(_ request: AssistantRequest) async throws(AssistantError) -> AssistantReply
}

/// Limiti uguali a quelli del server, per avvisare prima di inviare.
enum AssistantLimits {
    static let messageMax = 500
    static let historyTurns = 8
    static let historyTextMax = 2000
}
