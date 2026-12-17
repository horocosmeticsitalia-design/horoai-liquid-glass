import Foundation

/// Timer di posa condiviso nel salone: `salons/{salonId}/timers/{timerId}`.
/// L'etichetta contiene solo dati tecnici ("8.3 · 30 vol" o "Servizio libero"),
/// mai il nome della cliente: arriva sulle notifiche e sulla schermata bloccata.
struct PosaTimer: Identifiable, Equatable, Sendable {
    let id: String
    var label: String
    var clientID: String?
    var totalSeconds: Int
    var startedAt: Date
    var pausedAt: Date?
    var remainingSecondsWhenPaused: Int?
    var createdBy: String

    /// Limiti delle regole del database.
    static let secondsRange = 60...7200
    static let labelRange = 1...80
    static let extraTime = 5 * 60

    var isPaused: Bool { pausedAt != nil }

    /// Secondi che mancano, mai sotto zero.
    func remaining(at now: Date) -> Int {
        if isPaused { return max(0, remainingSecondsWhenPaused ?? 0) }
        let elapsed = Int(now.timeIntervalSince(startedAt).rounded(.down))
        return max(0, totalSeconds - elapsed)
    }

    func isFinished(at now: Date) -> Bool {
        remaining(at: now) == 0
    }

    /// Secondi passati dalla fine della posa (0 se non è finita o è in pausa).
    func overtime(at now: Date) -> Int {
        guard let endDate, now > endDate else { return 0 }
        return Int(now.timeIntervalSince(endDate).rounded(.down))
    }

    /// Ultimi cinque minuti: l'anello diventa oro.
    func isAlmostDone(at now: Date) -> Bool {
        !isPaused && (1..<300).contains(remaining(at: now))
    }

    /// Avanzamento da 0 (appena partito) a 1 (finito).
    func progress(at now: Date) -> Double {
        guard totalSeconds > 0 else { return 1 }
        return min(1, max(0, 1 - Double(remaining(at: now)) / Double(totalSeconds)))
    }

    /// Quando suona, se sta correndo.
    var endDate: Date? {
        isPaused ? nil : startedAt.addingTimeInterval(TimeInterval(totalSeconds))
    }

    /// "12:05" oppure "1:02:05".
    static func clock(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let secs = seconds % 60
        let two = { (value: Int) in value < 10 ? "0\(value)" : "\(value)" }
        return hours > 0 ? "\(hours):\(two(minutes)):\(two(secs))" : "\(minutes):\(two(secs))"
    }

    static func normalizedLabel(_ raw: String) -> String? {
        let label = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return labelRange.contains(label.count) ? label : nil
    }

    // MARK: Cambi di stato (calcolati qui, scritti dal database)

    /// Ferma il conto lasciando il tempo che manca.
    func paused(at now: Date) -> PosaTimer {
        guard !isPaused else { return self }
        var copy = self
        copy.remainingSecondsWhenPaused = remaining(at: now)
        copy.pausedAt = now
        return copy
    }

    /// Riparte spostando l'avvio indietro di quanto era già passato:
    /// la durata totale non cambia, quindi resta nei limiti del server.
    func resumed(at now: Date) -> PosaTimer {
        guard isPaused else { return self }
        var copy = self
        let elapsed = totalSeconds - (remainingSecondsWhenPaused ?? 0)
        copy.startedAt = now.addingTimeInterval(-TimeInterval(elapsed))
        copy.pausedAt = nil
        copy.remainingSecondsWhenPaused = nil
        return copy
    }

    /// Cinque minuti in più, anche a posa finita, senza superare le due ore.
    /// Nil se non c'è più spazio.
    func extended(at now: Date, by seconds: Int = extraTime) -> PosaTimer? {
        var copy = self
        if isPaused {
            let remaining = remainingSecondsWhenPaused ?? 0
            copy.totalSeconds += seconds
            copy.remainingSecondsWhenPaused = remaining + seconds
        } else if isFinished(at: now) {
            // A posa finita si riparte da adesso.
            copy.startedAt = now
            copy.totalSeconds = seconds
        } else {
            copy.totalSeconds += seconds
        }
        return Self.secondsRange.contains(copy.totalSeconds) ? copy : nil
    }
}
