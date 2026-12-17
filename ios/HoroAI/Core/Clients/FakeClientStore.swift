#if DEBUG
import Foundation

/// Schede finte, solo nelle versioni di sviluppo: anteprime e test.
/// Persone inventate, nessun contatto con il server.
final class FakeClientStore: ClientStore {
    private(set) var clients: [Client]
    var services: [String: [ServiceRecord]]
    var rejection: DataError?
    private var listeners: [UUID: @MainActor @Sendable (Result<[Client], DataError>) -> Void] = [:]
    private var nextID = 1

    init(clients: [Client] = FakeClientStore.sampleClients, services: [String: [ServiceRecord]] = FakeClientStore.sampleServices) {
        self.clients = clients
        self.services = services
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
        onChange(.success(services[clientID] ?? []))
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

    private func notify() {
        for listener in listeners.values {
            listener(.success(clients))
        }
    }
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

    static var sampleServices: [String: [ServiceRecord]] {
        let calendar = Calendar.current
        func daysAgo(_ days: Int) -> Date { calendar.date(byAdding: .day, value: -days, to: .now) ?? .now }
        return [
            "giulia": [
                ServiceRecord(id: "s1", type: .touchUp, date: daysAgo(0), colors: ["6.3"], oxidantVol: 20, minutes: 30, outcome: nil, notes: nil),
                ServiceRecord(id: "s2", type: .color, date: daysAgo(64), colors: ["6.3", "6.0"], oxidantVol: 20, minutes: 35, outcome: nil, notes: nil),
                ServiceRecord(id: "s3", type: .gloss, date: daysAgo(120), colors: ["7.3"], oxidantVol: 10, minutes: 20, outcome: nil, notes: nil),
            ],
        ]
    }
}
#endif
