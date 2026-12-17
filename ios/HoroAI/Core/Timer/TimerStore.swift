import Foundation

/// Timer di posa del salone. Chi può leggerli e cambiarli lo decidono le regole del database.
protocol TimerStore: AnyObject {
    func observeTimers(
        salonID: String,
        onChange: @escaping @MainActor @Sendable (Result<[PosaTimer], DataError>) -> Void
    ) -> any ListenerToken

    /// Avvia un timer e restituisce subito il suo codice.
    func startTimer(
        label: String,
        seconds: Int,
        clientID: String?,
        startedAt: Date,
        salonID: String,
        createdBy uid: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    ) throws(DataError) -> String

    /// Scrive pausa, ripresa o minuti in più.
    func update(
        _ timer: PosaTimer,
        salonID: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    )

    /// Chiude il timer a posa finita.
    func remove(
        timerID: String,
        salonID: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    )
}
