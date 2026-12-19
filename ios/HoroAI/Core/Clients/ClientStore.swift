import Foundation

/// Ascolto attivo di dati che cambiano: si ferma con `cancel()`.
protocol ListenerToken: AnyObject {
    func cancel()
}

/// Accesso alle schede clienti di un salone. Chi può leggere e scrivere
/// lo decidono le regole del database, non questo codice.
protocol ClientStore: AnyObject {
    /// Segue tutte le clienti del salone. Riceve subito i dati in memoria, poi ogni modifica.
    func observeClients(
        salonID: String,
        onChange: @escaping @MainActor @Sendable (Result<[Client], DataError>) -> Void
    ) -> any ListenerToken

    /// Segue lo storico dei servizi di una cliente, dal più recente.
    func observeServices(
        clientID: String,
        salonID: String,
        onChange: @escaping @MainActor @Sendable (Result<[ServiceRecord], DataError>) -> Void
    ) -> any ListenerToken

    /// Segue i servizi di tutto il salone da una data in poi, per Andamento.
    func observeSalonServices(
        salonID: String,
        since: Date,
        onChange: @escaping @MainActor @Sendable (Result<[ServiceActivity], DataError>) -> Void
    ) -> any ListenerToken

    /// Crea la scheda e restituisce subito il suo codice: la scrittura parte anche senza rete.
    /// Se il server la rifiuta, la scheda sparisce dall'elenco e arriva `onRejected`.
    func addClient(
        _ draft: ClientDraft,
        salonID: String,
        createdBy uid: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    ) throws(DataError) -> String

    /// Mette o toglie la cliente da "Da richiamare".
    func setRecall(
        _ recall: Bool,
        clientID: String,
        salonID: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    )

    /// Registra com'è stata applicata la formula prevista di una visita, nello stesso servizio:
    /// la formula prevista non cambia e non nasce un secondo servizio.
    /// Chi registra e quando li decide il server. La modifica compare subito nello storico;
    /// `onResult` arriva quando il server risponde, e un rifiuto riporta lo storico com'era.
    func recordApplication(
        _ change: ApplicationChange,
        serviceID: String,
        clientID: String,
        salonID: String,
        by uid: String,
        onResult: @escaping @MainActor @Sendable (Result<Void, DataError>) -> Void
    )
}
