#if DEBUG
import Foundation

/// Timer finti, solo nelle versioni di sviluppo: anteprime e test.
final class FakeTimerStore: TimerStore {
    private(set) var timers: [PosaTimer]
    var rejection: DataError?
    private var listeners: [UUID: @MainActor @Sendable (Result<[PosaTimer], DataError>) -> Void] = [:]
    private var nextID = 1

    init(timers: [PosaTimer] = []) {
        self.timers = timers
    }

    func observeTimers(
        salonID: String,
        onChange: @escaping @MainActor @Sendable (Result<[PosaTimer], DataError>) -> Void
    ) -> any ListenerToken {
        let id = UUID()
        listeners[id] = onChange
        onChange(.success(timers))
        return FakeTimerToken { [weak self] in self?.listeners[id] = nil }
    }

    func startTimer(
        label: String,
        seconds: Int,
        clientID: String?,
        startedAt: Date,
        salonID: String,
        createdBy uid: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    ) throws(DataError) -> String {
        guard let label = PosaTimer.normalizedLabel(label), PosaTimer.secondsRange.contains(seconds) else {
            throw .invalidData
        }
        if let rejection {
            onRejected(rejection)
            return "rejected"
        }
        let id = "timer-\(nextID)"
        nextID += 1
        timers.append(PosaTimer(
            id: id, label: label, clientID: clientID, totalSeconds: seconds,
            startedAt: startedAt, pausedAt: nil, remainingSecondsWhenPaused: nil, createdBy: uid
        ))
        notify()
        return id
    }

    func update(_ timer: PosaTimer, salonID: String, onRejected: @escaping @MainActor @Sendable (DataError) -> Void) {
        if let rejection {
            onRejected(rejection)
            return
        }
        guard let index = timers.firstIndex(where: { $0.id == timer.id }) else { return }
        timers[index] = timer
        notify()
    }

    func remove(timerID: String, salonID: String, onRejected: @escaping @MainActor @Sendable (DataError) -> Void) {
        if let rejection {
            onRejected(rejection)
            return
        }
        timers.removeAll { $0.id == timerID }
        notify()
    }

    /// Come il database quando la formula avvia la posa: il timer arriva con il suo codice.
    func insert(_ timer: PosaTimer) {
        timers.removeAll { $0.id == timer.id }
        timers.append(timer)
        notify()
    }

    /// Come il database quando annulla una scrittura rifiutata.
    func discard(timerID: String) {
        timers.removeAll { $0.id == timerID }
        notify()
    }

    private func notify() {
        for listener in listeners.values {
            listener(.success(timers))
        }
    }
}

private final class FakeTimerToken: ListenerToken {
    private var onCancel: (() -> Void)?

    init(_ onCancel: @escaping () -> Void) {
        self.onCancel = onCancel
    }

    func cancel() {
        onCancel?()
        onCancel = nil
    }
}

extension FakeTimerStore {
    /// Due pose in corso per le foto delle schermate: una di Giulia, una libera in pausa.
    static var sampleTimers: [PosaTimer] {
        [
            PosaTimer(
                id: "t1", label: "6.3 · 20 vol", clientID: "giulia", totalSeconds: 1800,
                startedAt: .now.addingTimeInterval(-1080), pausedAt: nil, remainingSecondsWhenPaused: nil, createdBy: "uid-demo"
            ),
            PosaTimer(
                id: "t2", label: String(localized: "Servizio libero"), clientID: nil, totalSeconds: 1200,
                startedAt: .now.addingTimeInterval(-300), pausedAt: .now, remainingSecondsWhenPaused: 900, createdBy: "uid-demo"
            ),
        ]
    }
}

/// Notifiche finte: tiene in memoria cosa sarebbe programmato.
final class FakePosaNotifier: PosaNotifying {
    private(set) var scheduled: [String: Date] = [:]
    var allowed = true
    private(set) var permissionRequests = 0

    func requestPermissionIfNeeded() async -> Bool {
        permissionRequests += 1
        return allowed
    }

    func sync(_ alarms: [PosaAlarm]) async {
        scheduled = Dictionary(uniqueKeysWithValues: alarms.map { ($0.id, $0.fireDate) })
    }
}
#endif
