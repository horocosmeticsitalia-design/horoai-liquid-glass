import Foundation
import Observation

/// Le clienti del salone, sempre aggiornate dal database.
/// Lo condividono Oggi, Clienti e la scheda cliente.
@Observable
final class ClientsModel {
    enum Filter: CaseIterable, Hashable {
        case all
        case today
        case recall

        var title: String {
            switch self {
            case .all: String(localized: "Tutte")
            case .today: String(localized: "Oggi")
            case .recall: String(localized: "Da richiamare")
            }
        }
    }

    private(set) var clients: [Client] = []
    private(set) var isLoading = true
    private(set) var loadError: DataError?
    /// Avviso breve da mostrare in basso, con eventuale annullamento.
    var toast: Toast?

    let salonID: String
    @ObservationIgnored private let uid: String
    @ObservationIgnored let store: any ClientStore
    @ObservationIgnored private var token: (any ListenerToken)?

    init(store: any ClientStore, salonID: String, uid: String) {
        self.store = store
        self.salonID = salonID
        self.uid = uid
    }

    func start() {
        guard token == nil else { return }
        token = store.observeClients(salonID: salonID) { [weak self] result in
            guard let self else { return }
            isLoading = false
            switch result {
            case .success(let clients):
                self.clients = clients
                loadError = nil
            case .failure(let error):
                loadError = error
            }
        }
    }

    func stop() {
        token?.cancel()
        token = nil
    }

    func client(id: String) -> Client? {
        clients.first { $0.id == id }
    }

    /// Elenco filtrato e in ordine alfabetico.
    func clients(matching query: String, filter: Filter, now: Date = .now) -> [Client] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        return clients
            .filter { client in
                if !needle.isEmpty, !client.fullName.localizedStandardContains(needle) { return false }
                switch filter {
                case .all: return true
                case .today: return client.hadServiceToday(now: now)
                case .recall: return client.recall
                }
            }
            .sorted { $0.fullName.localizedStandardCompare($1.fullName) == .orderedAscending }
    }

    /// Crea la scheda e restituisce il suo codice, per aprirla subito.
    func add(_ draft: ClientDraft) throws(DataError) -> String {
        let id = try store.addClient(draft, salonID: salonID, createdBy: uid) { [weak self] error in
            self?.toast = Toast(text: error.message)
        }
        if let name = ClientValidation.splitName(draft.fullName) {
            toast = Toast(text: String(localized: "\(name.first) \(name.last) aggiunta alle clienti."))
        }
        return id
    }

    func setRecall(_ recall: Bool, for client: Client, undoable: Bool = true) {
        store.setRecall(recall, clientID: client.id, salonID: salonID) { [weak self] error in
            self?.toast = Toast(text: error.message)
        }
        guard undoable else { return }
        let text = recall
            ? String(localized: "\(client.fullName) aggiunta a «Da richiamare».")
            : String(localized: "\(client.fullName) tolta da «Da richiamare».")
        toast = Toast(text: text) { [weak self] in
            self?.setRecall(!recall, for: client, undoable: false)
        }
    }

    // MARK: Formula applicata

    /// Vero se si può ancora registrare com'è andata questa visita: stesse condizioni del server.
    func canRecordApplication(on service: ServiceRecord, isOwner: Bool) -> Bool {
        ApplicationRules.canRecord(on: service, uid: uid, isOwner: isOwner)
    }

    /// Vero se il codice è di chi sta usando l'app: nello storico compare "te".
    func isCurrentUser(_ id: String?) -> Bool {
        id == uid
    }

    /// Registra com'è stata applicata la formula prevista di una visita: A1 invariata,
    /// variante confermata o variante da completare. La formula prevista non cambia mai
    /// e la visita resta una sola, anche in Andamento.
    /// Si aspetta la risposta del server al massimo `wait`. Se tarda, la registrazione è già
    /// sul telefono e parte da sola: un rifiuto arriva poi come avviso e lo storico torna com'era.
    /// Un rifiuto entro l'attesa torna come errore: quello che si era scritto resta sullo schermo.
    func recordApplication(
        _ change: ApplicationChange,
        on service: ServiceRecord,
        clientID: String,
        isOwner: Bool,
        waitingAtMost wait: Duration = FormulasModel.confirmationWait
    ) async throws(DataError) -> ApplicationSaveOutcome {
        guard ApplicationRules.canRecord(on: service, uid: uid, isOwner: isOwner) else { throw .permissionDenied }
        guard let planned = service.plannedFormula, ApplicationRules.isValid(change, for: planned) else { throw .invalidData }
        let name = client(id: clientID)?.firstName
        let reply = ServerReply<Result<ApplicationSaveOutcome, DataError>>()
        let result: Result<ApplicationSaveOutcome, DataError> = await withCheckedContinuation { continuation in
            reply.wait(with: continuation)
            store.recordApplication(change, serviceID: service.id, clientID: clientID, salonID: salonID, by: uid) { [weak self] result in
                switch result {
                case .success:
                    reply.deliver(.success(.saved))
                case .failure(let error):
                    // La schermata non aspetta più: il rifiuto arriva come avviso.
                    if !reply.deliver(.failure(error)) {
                        let text = name.map { String(localized: "Formula usata con \($0) non registrata. \(error.message)") }
                            ?? String(localized: "Formula usata non registrata. \(error.message)")
                        self?.toast = Toast(text: text)
                    }
                }
            }
            reply.stopWaiting(after: wait, answering: .success(.pending))
        }
        return try result.get()
    }
}

/// Avviso breve in basso.
struct Toast: Identifiable {
    let id = UUID()
    let text: String
    var undo: (() -> Void)?
}
