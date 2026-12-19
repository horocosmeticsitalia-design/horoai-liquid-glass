#if DEBUG
import Foundation

/// Schede e ricette finte, solo nelle versioni di sviluppo: anteprime e test.
/// Persone inventate, nessun contatto con il server.
final class FakeClientStore: ClientStore, FormulaStore {
    private(set) var clients: [Client]
    var services: [String: [ServiceRecord]]
    private(set) var recipes: [Recipe]
    /// Ultime formule registrate, per i test.
    private(set) var recordedFormulas: [Formula] = []
    var rejection: DataError?
    /// Timer finti della stessa sessione: la posa avviata dalla formula compare tra quelli in corso.
    var timerStore: FakeTimerStore?
    /// Senza rete: le scritture restano sul telefono e la risposta del server arriva con `reconnect()`.
    var isOffline = false
    private var waitingAnswers: [() -> Void] = []
    /// Titolari del salone finto, come il ruolo `owner` per le regole del database.
    var ownerIDs: Set<String> = ["uid-demo"]
    /// Registrazioni dell'applicazione accettate, per i test.
    private(set) var recordedApplications: [ApplicationChange] = []
    private var listeners: [UUID: @MainActor @Sendable (Result<[Client], DataError>) -> Void] = [:]
    private var serviceListeners: [UUID: ServiceListener] = [:]
    private var recipeListeners: [UUID: @MainActor @Sendable (Result<[Recipe], DataError>) -> Void] = [:]
    private var nextID = 1

    init(
        clients: [Client] = FakeClientStore.sampleClients,
        services: [String: [ServiceRecord]] = FakeClientStore.sampleServices,
        recipes: [Recipe] = FakeClientStore.sampleRecipes
    ) {
        self.clients = clients
        self.services = services
        self.recipes = recipes
    }

    func observeClients(
        salonID: String,
        onChange: @escaping @MainActor @Sendable (Result<[Client], DataError>) -> Void
    ) -> any ListenerToken {
        let id = UUID()
        listeners[id] = onChange
        onChange(.success(clients))
        return FakeToken { [weak self] in self?.listeners[id] = nil }
    }

    func observeServices(
        clientID: String,
        salonID: String,
        onChange: @escaping @MainActor @Sendable (Result<[ServiceRecord], DataError>) -> Void
    ) -> any ListenerToken {
        let id = UUID()
        serviceListeners[id] = ServiceListener(clientID: clientID, onChange: onChange)
        onChange(.success(services[clientID] ?? []))
        return FakeToken { [weak self] in self?.serviceListeners[id] = nil }
    }

    func observeSalonServices(
        salonID: String,
        since: Date,
        onChange: @escaping @MainActor @Sendable (Result<[ServiceActivity], DataError>) -> Void
    ) -> any ListenerToken {
        let list = services.flatMap { clientID, records in
            records.map { ServiceActivity(id: $0.id, clientID: clientID, date: $0.date, tones: $0.colors) }
        }
        onChange(.success(list.filter { $0.date >= since }.sorted { $0.date < $1.date }))
        return FakeToken {}
    }

    func addClient(
        _ draft: ClientDraft,
        salonID: String,
        createdBy uid: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    ) throws(DataError) -> String {
        guard ClientValidation.problems(in: draft).isEmpty, let name = ClientValidation.splitName(draft.fullName) else {
            throw .invalidData
        }
        if let rejection {
            onRejected(rejection)
            return "rejected"
        }
        let id = "new-\(nextID)"
        nextID += 1
        let phone = ClientValidation.normalizedPhone(draft.phone)
        let notes = ClientValidation.normalizedNotes(draft.notes)
        clients.append(Client(
            id: id,
            firstName: name.first,
            lastName: name.last,
            tone: draft.tone,
            health: nil,
            consents: ClientConsents(data: true, photos: draft.photoConsent),
            phone: phone.isEmpty ? nil : phone,
            notes: notes.isEmpty ? nil : notes,
            lastServiceAt: nil,
            recall: false,
            createdAt: .now
        ))
        notify()
        return id
    }

    func setRecall(
        _ recall: Bool,
        clientID: String,
        salonID: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    ) {
        if let rejection {
            onRejected(rejection)
            return
        }
        guard let index = clients.firstIndex(where: { $0.id == clientID }) else { return }
        clients[index].recall = recall
        notify()
    }

    /// Come farebbe il server dopo `deleteClient`: la scheda sparisce con il suo storico.
    func removeClient(id clientID: String) {
        clients.removeAll { $0.id == clientID }
        services[clientID] = nil
        notify()
        notifyServices(of: clientID)
    }

    func recordApplication(
        _ change: ApplicationChange,
        serviceID: String,
        clientID: String,
        salonID: String,
        by uid: String,
        onResult: @escaping @MainActor @Sendable (Result<Void, DataError>) -> Void
    ) {
        guard let index = services[clientID]?.firstIndex(where: { $0.id == serviceID }),
              let service = services[clientID]?[index]
        else {
            onResult(.failure(.unknown))
            return
        }
        // Come le regole del database: serve la formula prevista con i grammi, le conferme sono
        // definitive e una variazione da completare la cambia solo chi l'ha salvata o il titolare.
        guard let planned = service.plannedFormula, ApplicationRules.isValid(change, for: planned) else {
            onResult(.failure(.permissionDenied))
            return
        }
        switch service.application?.kind {
        case .unchanged, .modified:
            onResult(.failure(.permissionDenied))
            return
        case .draft where service.application?.draftBy != uid && !ownerIDs.contains(uid):
            onResult(.failure(.permissionDenied))
            return
        default:
            break
        }
        if let rejection, !isOffline {
            onResult(.failure(rejection))
            return
        }
        // Come la copia sul telefono: lo storico cambia subito, poi arriva la risposta del server.
        let previous = service.application
        services[clientID]?[index].application = Self.applying(change, over: previous, by: uid, at: .now)
        recordedApplications.append(change)
        notifyServices(of: clientID)
        let answer: () -> Void = { [weak self] in
            guard let self else { return }
            guard let rejection = self.rejection else {
                onResult(.success(()))
                return
            }
            // Rifiuto: la visita torna com'era.
            if let position = self.services[clientID]?.firstIndex(where: { $0.id == serviceID }) {
                self.services[clientID]?[position].application = previous
            }
            if let last = self.recordedApplications.lastIndex(of: change) {
                self.recordedApplications.remove(at: last)
            }
            self.notifyServices(of: clientID)
            onResult(.failure(rejection))
        }
        if isOffline {
            waitingAnswers.append(answer)
        } else {
            answer()
        }
    }

    /// Lo stato che il server salverebbe: chi registra e quando li decide lui.
    static func applying(_ change: ApplicationChange, over previous: FormulaApplication?, by uid: String, at date: Date) -> FormulaApplication {
        switch change {
        case .unchanged:
            FormulaApplication(kind: .unchanged, appliedBy: uid, appliedAt: date)
        case .modified(let colorGrams, let oxidantGrams, let reason):
            FormulaApplication(
                kind: .modified, colorGrams: colorGrams, oxidantGrams: oxidantGrams, reason: reason,
                appliedBy: uid, appliedAt: date, draftBy: previous?.draftBy, draftAt: previous?.draftAt
            )
        case .draft(let colorGrams, let oxidantGrams, let reason):
            FormulaApplication(
                kind: .draft, colorGrams: colorGrams, oxidantGrams: oxidantGrams, reason: reason,
                draftBy: uid, draftAt: date
            )
        }
    }

    // MARK: Ricette e formule

    func observeRecipes(
        salonID: String,
        onChange: @escaping @MainActor @Sendable (Result<[Recipe], DataError>) -> Void
    ) -> any ListenerToken {
        let id = UUID()
        recipeListeners[id] = onChange
        onChange(.success(sortedRecipes))
        return FakeToken { [weak self] in self?.recipeListeners[id] = nil }
    }

    func addRecipe(
        name: String,
        formula: Formula,
        salonID: String,
        createdBy uid: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    ) throws(DataError) -> String {
        guard let name = Recipe.normalizedName(name), formula.isValid else { throw .invalidData }
        if let rejection {
            onRejected(rejection)
            return "rejected"
        }
        let id = "recipe-\(nextID)"
        nextID += 1
        recipes.append(Recipe(id: id, name: name, formula: formula, notes: nil, createdAt: .now))
        for listener in recipeListeners.values {
            listener(.success(sortedRecipes))
        }
        return id
    }

    func recordServiceAndStartPosa(
        _ formula: Formula,
        type: ServiceType,
        clientID: String,
        posa: PosaStart,
        ids: PosaRecordIDs,
        salonID: String,
        createdBy uid: String,
        onResult: @escaping @MainActor @Sendable (Result<Void, DataError>) -> Void
    ) throws(DataError) {
        guard
            formula.isValid,
            ids.areValid,
            let label = PosaTimer.normalizedLabel(posa.label),
            PosaTimer.secondsRange.contains(posa.seconds)
        else { throw .invalidData }
        // Come le regole del database: un servizio già scritto non si riscrive da capo.
        if services[clientID]?.contains(where: { $0.id == ids.serviceID }) == true {
            onResult(.failure(.permissionDenied))
            return
        }
        if let rejection, !isOffline {
            onResult(.failure(rejection))
            return
        }
        // Come la copia sul telefono: tutto compare subito, poi arriva la risposta del server.
        let previousLastService = clients.first { $0.id == clientID }?.lastServiceAt
        recordedFormulas.append(formula)
        services[clientID, default: []].insert(ServiceRecord(
            id: ids.serviceID, type: type, date: .now,
            colors: formula.colors.map(\.tone), colorGrams: formula.colors.map(\.grams),
            oxidantVol: formula.oxidantVol, oxidantGrams: formula.oxidantGrams,
            minutes: formula.minutes, outcome: nil, notes: nil
        ), at: 0)
        setLastService(.now, clientID: clientID)
        notifyServices(of: clientID)
        timerStore?.insert(PosaTimer(
            id: ids.timerID, label: label, clientID: clientID, totalSeconds: posa.seconds,
            startedAt: posa.startedAt, pausedAt: nil, remainingSecondsWhenPaused: nil, createdBy: uid
        ))
        let answer: () -> Void = { [weak self] in
            guard let self else { return }
            guard let rejection = self.rejection else {
                onResult(.success(()))
                return
            }
            // Rifiuto: il server annulla tutto insieme.
            if let index = self.recordedFormulas.lastIndex(of: formula) {
                self.recordedFormulas.remove(at: index)
            }
            self.services[clientID]?.removeAll { $0.id == ids.serviceID }
            self.notifyServices(of: clientID)
            self.setLastService(previousLastService, clientID: clientID)
            self.timerStore?.discard(timerID: ids.timerID)
            onResult(.failure(rejection))
        }
        if isOffline {
            waitingAnswers.append(answer)
        } else {
            answer()
        }
    }

    /// Torna la rete: arrivano le risposte del server rimaste in attesa.
    func reconnect() {
        isOffline = false
        let answers = waitingAnswers
        waitingAnswers = []
        answers.forEach { $0() }
    }

    private func setLastService(_ date: Date?, clientID: String) {
        guard let index = clients.firstIndex(where: { $0.id == clientID }) else { return }
        clients[index].lastServiceAt = date
        notify()
    }

    private var sortedRecipes: [Recipe] {
        recipes.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func notify() {
        for listener in listeners.values {
            listener(.success(clients))
        }
    }

    private func notifyServices(of clientID: String) {
        let records = services[clientID] ?? []
        for listener in serviceListeners.values where listener.clientID == clientID {
            listener.onChange(.success(records))
        }
    }
}

/// Chi segue lo storico di una cliente.
private struct ServiceListener {
    let clientID: String
    let onChange: @MainActor @Sendable (Result<[ServiceRecord], DataError>) -> Void
}

private final class FakeToken: ListenerToken {
    private var onCancel: (() -> Void)?

    init(_ onCancel: @escaping () -> Void) {
        self.onCancel = onCancel
    }

    func cancel() {
        onCancel?()
        onCancel = nil
    }
}

extension FakeClientStore {
    static var sampleClients: [Client] {
        let calendar = Calendar.current
        let today = Date.now
        func daysAgo(_ days: Int) -> Date? { calendar.date(byAdding: .day, value: -days, to: today) }
        func year(_ year: Int) -> Date? { calendar.date(from: DateComponents(year: year, month: 3, day: 1)) }
        return [
            Client(
                id: "giulia", firstName: "Giulia", lastName: "Rinaldi", tone: "6.3",
                health: HairHealth(roots: 88, lengths: 74, ends: 55),
                consents: ClientConsents(data: true, photos: true), phone: nil,
                notes: "Preferisce riflessi dorati morbidi. Cute sensibile: niente ossidante oltre 20 vol sulle radici.",
                lastServiceAt: today, recall: false, createdAt: year(2022)
            ),
            Client(
                id: "chiara", firstName: "Chiara", lastName: "Moretti", tone: "9.03",
                health: HairHealth(roots: 68, lengths: 52, ends: 38),
                consents: ClientConsents(data: true, photos: false), phone: nil,
                notes: "Biondo freddo luminoso, senza riflessi gialli.",
                lastServiceAt: daysAgo(20), recall: false, createdAt: year(2023)
            ),
            Client(
                id: "elena", firstName: "Elena", lastName: "Ferri", tone: "6.0",
                health: HairHealth(roots: 86, lengths: 80, ends: 72),
                consents: ClientConsents(data: true, photos: true), phone: nil,
                notes: "Copertura completa dei bianchi, tono 6 naturale.",
                lastServiceAt: daysAgo(28), recall: true, createdAt: year(2020)
            ),
            Client(
                id: "sofia", firstName: "Sofia", lastName: "Marino", tone: "5.0",
                health: nil,
                consents: ClientConsents(data: true, photos: false), phone: nil, notes: nil,
                lastServiceAt: nil, recall: false, createdAt: year(2024)
            ),
        ]
    }

    static var sampleRecipes: [Recipe] {
        [
            Recipe(
                id: "miele", name: "Biondo miele",
                formula: Formula(colors: [ColorPortion(tone: "8.3", grams: 40)], oxidantVol: 30, oxidantGrams: 60, minutes: 30),
                notes: nil, createdAt: nil
            ),
            Recipe(
                id: "copertura", name: "Copertura naturale",
                formula: Formula(
                    colors: [ColorPortion(tone: "6.3", grams: 20), ColorPortion(tone: "6.0", grams: 20)],
                    oxidantVol: 20, oxidantGrams: 60, minutes: 40
                ),
                notes: nil, createdAt: nil
            ),
            Recipe(
                id: "gloss", name: "Gloss dorato",
                formula: Formula(colors: [ColorPortion(tone: "7.3", grams: 30)], oxidantVol: 10, oxidantGrams: 45, minutes: 20),
                notes: nil, createdAt: nil
            ),
        ]
    }

    /// Storico finto. Ci sono tutti i casi: formula da confermare, applicata, modificata,
    /// variazione da completare e servizi vecchi senza grammi, che restano non confermati.
    static var sampleServices: [String: [ServiceRecord]] {
        let calendar = Calendar.current
        func daysAgo(_ days: Int, hour: Int = 10) -> Date {
            let day = calendar.date(byAdding: .day, value: -days, to: .now) ?? .now
            return days == 0 ? day : calendar.date(bySettingHour: hour, minute: 30, second: 0, of: day) ?? day
        }
        return [
            "giulia": [
                ServiceRecord(
                    id: "s1", type: .touchUp, date: daysAgo(0), colors: ["6.3"], colorGrams: [40],
                    oxidantVol: 20, oxidantGrams: 60, minutes: 30, outcome: nil, notes: nil, createdBy: "uid-demo"
                ),
                ServiceRecord(
                    id: "s2", type: .color, date: daysAgo(64), colors: ["6.3", "6.0"], colorGrams: [20, 20],
                    oxidantVol: 20, oxidantGrams: 60, minutes: 35, outcome: nil, notes: nil, createdBy: "uid-marta",
                    application: FormulaApplication(
                        kind: .modified, colorGrams: [20, 30], oxidantGrams: 75,
                        reason: "Più capelli bianchi del previsto sulle tempie.",
                        appliedBy: "uid-marta", appliedAt: daysAgo(64, hour: 11)
                    )
                ),
                ServiceRecord(id: "s3", type: .gloss, date: daysAgo(120), colors: ["7.3"], oxidantVol: 10, minutes: 20, outcome: nil, notes: nil),
            ],
            "chiara": [
                ServiceRecord(id: "s4", type: .color, date: daysAgo(1), colors: ["9.03"], oxidantVol: 30, minutes: 35, outcome: nil, notes: nil),
                ServiceRecord(id: "s5", type: .gloss, date: daysAgo(2), colors: ["8.3"], oxidantVol: 10, minutes: 20, outcome: nil, notes: nil),
            ],
            "elena": [
                ServiceRecord(
                    id: "s6", type: .color, date: daysAgo(1), colors: ["6.0", "6.3"], colorGrams: [20, 20],
                    oxidantVol: 20, oxidantGrams: 60, minutes: 40, outcome: nil, notes: nil, createdBy: "uid-marta",
                    application: FormulaApplication(
                        kind: .draft, colorGrams: [25, 20], oxidantGrams: 70,
                        draftBy: "uid-marta", draftAt: daysAgo(1, hour: 11)
                    )
                ),
                ServiceRecord(
                    id: "s7", type: .touchUp, date: daysAgo(8), colors: ["6.3"], colorGrams: [40],
                    oxidantVol: 20, oxidantGrams: 60, minutes: 30, outcome: nil, notes: nil, createdBy: "uid-demo",
                    application: FormulaApplication(kind: .unchanged, appliedBy: "uid-demo", appliedAt: daysAgo(8, hour: 11))
                ),
            ],
        ]
    }
}
#endif
