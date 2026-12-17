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

    /// Scrive la formula nello storico della cliente e aggiorna il suo tono.
    func recordService(_ proposal: FormulaProposal, for client: Client) throws(DataError) {
        _ = try store.recordService(
            proposal.formula,
            type: proposal.serviceType,
            clientID: client.id,
            newTone: proposal.targetTone,
            salonID: salonID,
            createdBy: uid
        ) { [weak self] error in
            self?.notify?(Toast(text: error.message))
        }
        notify?(Toast(text: String(localized: "Formula salvata nella scheda di \(client.firstName).")))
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
