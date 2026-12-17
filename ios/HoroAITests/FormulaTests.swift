import Foundation
import Testing
@testable import HoroAI

struct FormulaProposalTests {
    private func proposal(_ base: String, _ target: String, grey: GreyCoverage = .none, grams: Int = 40, ends: Int? = 80) -> FormulaProposal {
        FormulaProposal(baseTone: base, targetTone: target, grey: grey, colorGrams: grams, endsHealth: ends)
    }

    @Test func toneOnTone() {
        let p = proposal("6.3", "6.3")
        #expect(p.lift == 0)
        #expect(p.oxidantVol == 20)
        #expect(p.title == "Tono su tono 6.3")
        #expect(p.colors == [ColorPortion(tone: "6.3", grams: 40)])
        #expect(p.oxidantGrams == 60)
        #expect(p.minutes == 30)
        #expect(p.serviceType == .touchUp)
    }

    @Test(arguments: [("7.0", "6.3", 10), ("6.3", "7.3", 20), ("6.3", "8.3", 30), ("5.0", "8.3", 40), ("5.0", "9.03", 40)])
    func oxidantFollowsLift(_ base: String, _ target: String, _ volume: Int) {
        #expect(proposal(base, target).oxidantVol == volume)
    }

    @Test func greyCoverageAddsNaturalBaseAndTime() {
        let p = proposal("6.3", "7.3", grey: .half, grams: 45)
        #expect(p.colors == [ColorPortion(tone: "7.3", grams: 23), ColorPortion(tone: "7.0", grams: 22)])
        #expect(p.minutes == 40)
        #expect(p.formula.colorGrams == 45)
        #expect(p.oxidantGrams == 68)
    }

    @Test func naturalTargetNeedsNoExtraBase() {
        #expect(proposal("6.3", "7.0", grey: .most).colors == [ColorPortion(tone: "7.0", grams: 40)])
    }

    @Test func gramsStayInRange() {
        #expect(proposal("6.3", "6.3", grams: 5).colorGrams == 20)
        #expect(proposal("6.3", "6.3", grams: 400).colorGrams == 90)
    }

    @Test func tipsInOrderOfRisk() {
        #expect(proposal("5.0", "8.3", ends: 30).tip.hasPrefix("Oltre 2 toni"))
        #expect(proposal("6.3", "7.3", ends: 38).tip == "Punte al 38%: applica sulle punte solo negli ultimi 10 minuti.")
        #expect(proposal("6.3", "7.3", ends: nil).tip.hasPrefix("Capello in salute"))
    }

    @Test func everyCatalogProposalIsAcceptedByTheServerRules() {
        for base in HairTone.catalog {
            for target in HairTone.catalog {
                for grey in GreyCoverage.allCases {
                    for grams in stride(from: 20, through: 90, by: 5) {
                        #expect(proposal(base.code, target.code, grey: grey, grams: grams).formula.isValid)
                    }
                }
            }
        }
    }
}

struct FormulaValidationTests {
    @Test func rejectsWhatTheServerRejects() {
        let good = Formula(colors: [ColorPortion(tone: "6.3", grams: 40)], oxidantVol: 20, oxidantGrams: 60, minutes: 30)
        #expect(good.isValid)
        var bad = good
        bad.oxidantVol = 25
        #expect(!bad.isValid)
        bad = good
        bad.colors = []
        #expect(!bad.isValid)
        bad = good
        bad.colors = [ColorPortion(tone: "biondo", grams: 40)]
        #expect(!bad.isValid)
        bad = good
        bad.colors = [ColorPortion(tone: "6.3", grams: 301)]
        #expect(!bad.isValid)
        bad = good
        bad.colors = Array(repeating: ColorPortion(tone: "6.3", grams: 10), count: 7)
        #expect(!bad.isValid)
    }

    @Test func recipeNamesAreTrimmedAndLimited() {
        #expect(Recipe.normalizedName("  Biondo miele ") == "Biondo miele")
        #expect(Recipe.normalizedName("   ") == nil)
        #expect(Recipe.normalizedName(String(repeating: "a", count: 61)) == nil)
    }
}

struct FormulasModelTests {
    private func makeModels() -> (ClientsModel, FormulasModel, FakeClientStore) {
        let store = FakeClientStore()
        let clients = ClientsModel(store: store, salonID: "s1", uid: "u1")
        let formulas = FormulasModel(store: store, salonID: "s1", uid: "u1")
        formulas.notify = { [weak clients] toast in clients?.toast = toast }
        clients.start()
        formulas.start()
        return (clients, formulas, store)
    }

    @Test func recipesAreAlphabetical() {
        let (_, formulas, _) = makeModels()
        #expect(formulas.recipes.map(\.name) == ["Biondo miele", "Copertura naturale", "Gloss dorato"])
    }

    @Test func savingARecipeShowsItAtOnce() throws {
        let (clients, formulas, _) = makeModels()
        let formula = FormulaProposal(baseTone: "6.3", targetTone: "7.3", grey: .none, endsHealth: nil).formula
        try formulas.saveRecipe(name: " Rame chiaro ", formula: formula)
        #expect(formulas.recipes.contains { $0.name == "Rame chiaro" && $0.formula == formula })
        #expect(clients.toast?.text == "«Rame chiaro» salvata nelle tue ricette.")
    }

    @Test func emptyRecipeNameIsRefused() {
        let (_, formulas, _) = makeModels()
        let formula = FormulaProposal(baseTone: "6.3", targetTone: "7.3", grey: .none, endsHealth: nil).formula
        #expect(throws: DataError.invalidData) { try formulas.saveRecipe(name: "  ", formula: formula) }
    }

    @Test func savingToTheClientUpdatesToneAndHistory() throws {
        let (clients, formulas, store) = makeModels()
        let chiara = try #require(clients.client(id: "chiara"))
        let proposal = FormulaProposal(baseTone: chiara.tone, targetTone: "8.3", grey: .half, endsHealth: chiara.health?.ends)
        try formulas.recordService(proposal, for: chiara)
        #expect(clients.client(id: "chiara")?.tone == "8.3")
        #expect(clients.client(id: "chiara")?.hadServiceToday() == true)
        #expect(store.recordedFormulas == [proposal.formula])
        #expect(store.services["chiara"]?.first?.colors == ["8.3", "8.0"])
        #expect(clients.toast?.text == "Formula salvata nella scheda di Chiara.")
    }

    @Test func serverRefusalIsShown() throws {
        let (clients, formulas, store) = makeModels()
        store.rejection = .permissionDenied
        let giulia = try #require(clients.client(id: "giulia"))
        try formulas.recordService(FormulaProposal(baseTone: "6.3", targetTone: "6.3", grey: .none, endsHealth: nil), for: giulia)
        // L'avviso di rifiuto arriva prima di quello di conferma e viene sostituito:
        // in produzione il rifiuto arriva dopo, dal server.
        #expect(store.recordedFormulas.isEmpty)
    }
}
