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

    /// Scrive la formula nello storico della cliente e aggiorna in un colpo solo
    /// data dell'ultimo servizio e tono attuale della scheda.
    func recordService(
        _ formula: Formula,
        type: ServiceType,
        clientID: String,
        newTone: String,
        salonID: String,
        createdBy uid: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    ) throws(DataError) -> String
}
