import Foundation
import Observation

/// Ricette del salone e salvataggio delle formule.
/// Lo condividono Oggi e il percorso "Crea formula".
@Observable
final class FormulasModel {
    private(set) var recipes: [Recipe] = []
    private(set) var isLoading = true
    private(set) var loadError: DataError?

    /// Dove mostrare gli avvisi brevi: lo imposta la schermata principale.
    @ObservationIgnored var notify: (@MainActor (Toast) -> Void)?

    let salonID: String
    @ObservationIgnored private let uid: String
    @ObservationIgnored private let store: any FormulaStore
    @ObservationIgnored private var token: (any ListenerToken)?

    init(store: any FormulaStore, salonID: String, uid: String) {
        self.store = store
        self.salonID = salonID
        self.uid = uid
    }

    func start() {
        guard token == nil else { return }
        token = store.observeRecipes(salonID: salonID) { [weak self] result in
            guard let self else { return }
            isLoading = false
            switch result {
            case .success(let recipes):
                self.recipes = recipes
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

    func recipe(id: String) -> Recipe? {
        recipes.first { $0.id == id }
    }

    /// Salva la formula tra le ricette del salone.
    func saveRecipe(name: String, formula: Formula) throws(DataError) {
        guard let clean = Recipe.normalizedName(name) else { throw .invalidData }
        _ = try store.addRecipe(name: clean, formula: formula, salonID: salonID, createdBy: uid) { [weak self] error in
            self?.notify?(Toast(text: error.message))
        }
        notify?(Toast(text: String(localized: "«\(clean)» salvata nelle tue ricette.")))
    }

    /// Quanto si aspetta la conferma del server prima di chiudere "Crea formula".
    static let confirmationWait: Duration = .seconds(3)

    /// Avvia la posa: formula nello storico con i suoi grammi, data dell'ultimo servizio e timer,
    /// in un'unica scrittura. Il tono della scheda non cambia.
    /// Si aspetta la conferma del server al massimo `wait`. Se tarda (rete lenta o assente)
    /// tutto è già sul telefono e parte da solo: un eventuale rifiuto arriva poi come avviso.
    /// Un rifiuto entro l'attesa torna come errore: si riprova con gli stessi `ids`, senza doppioni.
    func recordServiceAndStartPosa(
        _ proposal: FormulaProposal,
        for client: Client,
        ids: PosaRecordIDs,
        startedAt: Date,
        waitingAtMost wait: Duration = FormulasModel.confirmationWait
    ) async throws(DataError) -> PosaStartOutcome {
        let name = client.firstName
        let minutes = proposal.minutes
        let reply = ServerReply<Result<PosaStartOutcome, DataError>>()
        let result: Result<PosaStartOutcome, DataError> = await withCheckedContinuation { continuation in
            reply.wait(with: continuation)
            do throws(DataError) {
                try store.recordServiceAndStartPosa(
                    proposal.formula,
                    type: proposal.serviceType,
                    clientID: client.id,
                    posa: PosaStart(label: proposal.formula.summary, seconds: minutes * 60, startedAt: startedAt),
                    ids: ids,
                    salonID: salonID,
                    createdBy: uid
                ) { [weak self] result in
                    switch result {
                    case .success:
                        reply.deliver(.success(.saved))
                    case .failure(let error):
                        // La schermata non aspetta più: il rifiuto arriva come avviso.
                        if !reply.deliver(.failure(error)) {
                            self?.notify?(Toast(text: String(localized: "Formula e posa di \(name) non salvate. \(error.message)")))
                        }
                    }
                }
            } catch {
                reply.deliver(.failure(error))
            }
            reply.stopWaiting(after: wait, answering: .success(.pending))
        }
        let outcome = try result.get()
        switch outcome {
        case .saved:
            notify?(Toast(text: String(localized: "Formula salvata nella scheda di \(name). Posa avviata: \(minutes) min.")))
        case .pending:
            notify?(Toast(text: String(localized: "Posa avviata: \(minutes) min. La formula entra nella scheda di \(name) appena c'è connessione.")))
        }
        return outcome
    }
}

/// Com'è finito "Avvia posa".
enum PosaStartOutcome: Equatable, Sendable {
    /// Il server ha confermato: formula nello storico e timer in corso.
    case saved
    /// Il server non ha ancora risposto: tutto è sul telefono e si sincronizza da solo.
    case pending
}

/// Una risposta attesa una volta sola: dal server oppure, se tarda troppo, dall'attesa scaduta.
/// La usano l'avvio della posa e la registrazione della formula applicata.
final class ServerReply<Value: Sendable> {
    private var continuation: CheckedContinuation<Value, Never>?
    private var timeout: Task<Void, Never>?

    func wait(with continuation: CheckedContinuation<Value, Never>) {
        self.continuation = continuation
    }

    /// Consegna la risposta se qualcuno la aspetta ancora. Vero se consegnata adesso.
    @discardableResult
    func deliver(_ value: Value) -> Bool {
        guard let continuation else { return false }
        self.continuation = nil
        timeout?.cancel()
        timeout = nil
        continuation.resume(returning: value)
        return true
    }

    /// Passato `wait` senza risposta, smette di aspettare e consegna `fallback`.
    /// L'attesa tiene viva la risposta fino alla fine: chi aspetta riceve sempre qualcosa.
    func stopWaiting(after wait: Duration, answering fallback: Value) {
        guard continuation != nil else { return }
        timeout = Task { [self] in
            do {
                try await Task.sleep(for: wait)
            } catch {
                return
            }
            deliver(fallback)
        }
    }
}

/// Richiesta di aprire "Crea formula", con cliente o ricetta già scelte.
struct FormulaRequest: Identifiable, Equatable {
    let id = UUID()
    var clientID: String?
    var recipe: Recipe?
    /// Tono di arrivo già scelto: con la cliente si apre direttamente la proposta.
    var targetTone: String?
}
