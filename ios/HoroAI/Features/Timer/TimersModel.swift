import Foundation
import Observation

/// Le pose in corso nel salone, sempre aggiornate dal database.
/// Le notifiche di fine posa si programmano solo per i timer avviati da questo utente.
@Observable
final class TimersModel {
    private(set) var timers: [PosaTimer] = []
    private(set) var loadError: DataError?

    /// Dove mostrare gli avvisi brevi: lo imposta la schermata principale.
    @ObservationIgnored var notify: (@MainActor (Toast) -> Void)?
    /// Orologio sostituibile nei test.
    @ObservationIgnored var clock: () -> Date = { .now }

    let salonID: String
    @ObservationIgnored private let uid: String
    @ObservationIgnored private let store: any TimerStore
    @ObservationIgnored private let notifier: any PosaNotifying
    @ObservationIgnored private var token: (any ListenerToken)?
    @ObservationIgnored private var warnedAboutNotifications = false

    init(store: any TimerStore, notifier: any PosaNotifying, salonID: String, uid: String) {
        self.store = store
        self.notifier = notifier
        self.salonID = salonID
        self.uid = uid
    }

    func start() {
        guard token == nil else { return }
        token = store.observeTimers(salonID: salonID) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let timers):
                self.timers = timers
                loadError = nil
                Task { await self.syncAlarms() }
            case .failure(let error):
                loadError = error
            }
        }
    }

    func stop() {
        token?.cancel()
        token = nil
    }

    /// In corso prima (chi finisce prima in alto), poi quelli in pausa.
    func sortedTimers(at now: Date) -> [PosaTimer] {
        timers.sorted { lhs, rhs in
            if lhs.isPaused != rhs.isPaused { return !lhs.isPaused }
            return lhs.remaining(at: now) < rhs.remaining(at: now)
        }
    }

    /// Timer della cliente, se ne ha uno in corso.
    func timer(forClient clientID: String) -> PosaTimer? {
        timers.first { $0.clientID == clientID }
    }

    // MARK: Azioni

    func startPosa(label: String, minutes: Int, clientID: String?) throws(DataError) {
        _ = try store.startTimer(
            label: label,
            seconds: minutes * 60,
            clientID: clientID,
            startedAt: clock(),
            salonID: salonID,
            createdBy: uid
        ) { [weak self] error in
            self?.notify?(Toast(text: error.message))
        }
        askForNotificationsAfterStart()
    }

    /// Dopo l'avvio di una posa, anche dalla formula: chiede il permesso per l'avviso di fine posa.
    func askForNotificationsAfterStart() {
        Task { await askForNotifications() }
    }

    func pause(_ timer: PosaTimer) {
        write(timer.paused(at: clock()))
    }

    func resume(_ timer: PosaTimer) {
        write(timer.resumed(at: clock()))
    }

    func addFiveMinutes(_ timer: PosaTimer) {
        guard let extended = timer.extended(at: clock()) else {
            notify?(Toast(text: String(localized: "Una posa può durare al massimo due ore.")))
            return
        }
        write(extended)
    }

    func finish(_ timer: PosaTimer) {
        store.remove(timerID: timer.id, salonID: salonID) { [weak self] error in
            self?.notify?(Toast(text: error.message))
        }
    }

    private func write(_ timer: PosaTimer) {
        store.update(timer, salonID: salonID) { [weak self] error in
            self?.notify?(Toast(text: error.message))
        }
    }

    // MARK: Notifiche

    /// Notifiche da tenere programmate: i miei timer che stanno correndo.
    func alarms(at now: Date) -> [PosaAlarm] {
        timers.compactMap { timer in
            guard timer.createdBy == uid, let end = timer.endDate, end > now else { return nil }
            return PosaAlarm(id: timer.id, fireDate: end, body: timer.label)
        }
    }

    func syncAlarms() async {
        await notifier.sync(alarms(at: clock()))
    }

    private func askForNotifications() async {
        let allowed = await notifier.requestPermissionIfNeeded()
        guard !allowed, !warnedAboutNotifications else { return }
        warnedAboutNotifications = true
        notify?(Toast(text: String(localized: "Notifiche spente: a fine posa vedi l'avviso solo con l'app aperta. Puoi attivarle in Impostazioni.")))
    }
}
