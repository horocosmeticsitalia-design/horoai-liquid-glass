import Foundation

/// Ricette del salone e registrazione delle formule nello storico della cliente.
/// Chi può leggere e scrivere lo decidono le regole del database.
protocol FormulaStore: AnyObject {
    /// Segue le ricette del salone, in ordine di nome.
    func observeRecipes(
        salonID: String,
        onChange: @escaping @MainActor @Sendable (Result<[Recipe], DataError>) -> Void
    ) -> any ListenerToken

    /// Salva una ricetta e restituisce subito il suo codice.
    func addRecipe(
        name: String,
        formula: Formula,
        salonID: String,
        createdBy uid: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    ) throws(DataError) -> String

    /// Avvia la posa dalla formula con un'unica scrittura, tutta o niente:
    /// il servizio entra nello storico della cliente con i suoi grammi, la scheda segna
    /// la data dell'ultimo servizio e parte il timer. Il tono della scheda non cambia.
    /// I codici li sceglie chi chiama: un secondo invio con gli stessi codici non crea doppioni.
    /// `onResult` arriva quando il server conferma o rifiuta; senza rete, appena torna.
    func recordServiceAndStartPosa(
        _ formula: Formula,
        type: ServiceType,
        clientID: String,
        posa: PosaStart,
        ids: PosaRecordIDs,
        salonID: String,
        createdBy uid: String,
        onResult: @escaping @MainActor @Sendable (Result<Void, DataError>) -> Void
    ) throws(DataError)
}

/// Il timer che parte insieme al servizio.
struct PosaStart: Equatable, Sendable {
    var label: String
    var seconds: Int
    var startedAt: Date
}

/// Codici del servizio e del timer, scelti una volta sola per ogni "Crea formula".
/// Un nuovo tentativo dopo un rifiuto riusa gli stessi: il database non può
/// ritrovarsi con due servizi o due timer per la stessa posa.
struct PosaRecordIDs: Equatable, Sendable {
    let serviceID: String
    let timerID: String

    init(serviceID: String = PosaRecordIDs.makeID(), timerID: String = PosaRecordIDs.makeID()) {
        self.serviceID = serviceID
        self.timerID = timerID
    }

    /// Vero se si possono usare come codici di documento: solo lettere e cifre, da 1 a 64.
    var areValid: Bool {
        [serviceID, timerID].allSatisfy { id in
            (1...64).contains(id.count) && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
        }
    }

    /// 20 lettere e cifre casuali, come i codici che crea il database.
    static func makeID() -> String {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789")
        var generator = SystemRandomNumberGenerator()
        return String((0..<20).map { _ in alphabet[Int.random(in: 0..<alphabet.count, using: &generator)] })
    }
}
