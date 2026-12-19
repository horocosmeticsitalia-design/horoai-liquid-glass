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
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeModels() -> (ClientsModel, FormulasModel, FakeClientStore) {
        let store = FakeClientStore()
        store.timerStore = FakeTimerStore()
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

    @Test func startingThePosaKeepsTheToneAndSavesHistoryGramsAndTimer() async throws {
        let (clients, formulas, store) = makeModels()
        let chiara = try #require(clients.client(id: "chiara"))
        let proposal = FormulaProposal(baseTone: chiara.tone, targetTone: "8.3", grey: .half, endsHealth: chiara.health?.ends)
        let ids = PosaRecordIDs()
        let outcome = try await formulas.recordServiceAndStartPosa(proposal, for: chiara, ids: ids, startedAt: start)
        #expect(outcome == .saved)
        #expect(clients.client(id: "chiara")?.tone == "9.03", "All'avvio della posa il tono della scheda non cambia")
        #expect(clients.client(id: "chiara")?.hadServiceToday() == true)
        #expect(store.recordedFormulas == [proposal.formula])
        let record = try #require(store.services["chiara"]?.first)
        #expect(record.id == ids.serviceID)
        #expect(record.colors == ["8.3", "8.0"])
        #expect(record.colorGrams == [20, 20], "Nello storico i grammi della formula")
        #expect(record.oxidantGrams == 60)
        let timers = try #require(store.timerStore?.timers)
        #expect(timers.map(\.id) == [ids.timerID])
        #expect(timers.first?.clientID == "chiara")
        #expect(timers.first?.label == proposal.formula.summary)
        #expect(timers.first?.startedAt == start)
        #expect(proposal.minutes == 40)
        #expect(timers.first?.totalSeconds == 40 * 60)
        #expect(clients.toast?.text == "Formula salvata nella scheda di Chiara. Posa avviata: 40 min.")
    }

    @Test func aRefusalSavesNothingAndTheRetryCreatesNoDuplicates() async throws {
        let (clients, formulas, store) = makeModels()
        let giulia = try #require(clients.client(id: "giulia"))
        let historyBefore = store.services["giulia"]?.count ?? 0
        let proposal = FormulaProposal(baseTone: "6.3", targetTone: "6.3", grey: .none, endsHealth: nil)
        let ids = PosaRecordIDs()

        store.rejection = .permissionDenied
        await #expect(throws: DataError.permissionDenied) {
            try await formulas.recordServiceAndStartPosa(proposal, for: giulia, ids: ids, startedAt: start)
        }
        #expect(store.recordedFormulas.isEmpty)
        #expect(store.services["giulia"]?.count == historyBefore)
        #expect(store.timerStore?.timers.isEmpty == true, "Rifiutato tutto insieme: nessun timer")
        #expect(clients.client(id: "giulia")?.lastServiceAt == giulia.lastServiceAt)

        store.rejection = nil
        let outcome = try await formulas.recordServiceAndStartPosa(proposal, for: giulia, ids: ids, startedAt: start)
        #expect(outcome == .saved)
        #expect(store.services["giulia"]?.count == historyBefore + 1)
        #expect(store.timerStore?.timers.map(\.id) == [ids.timerID])
    }

    @Test func sendingTheSameCodesAgainCreatesNoDuplicates() async throws {
        let (clients, formulas, store) = makeModels()
        let elena = try #require(clients.client(id: "elena"))
        let historyBefore = store.services["elena"]?.count ?? 0
        let proposal = FormulaProposal(baseTone: elena.tone, targetTone: "6.0", grey: .none, endsHealth: nil)
        let ids = PosaRecordIDs()
        _ = try await formulas.recordServiceAndStartPosa(proposal, for: elena, ids: ids, startedAt: start)
        await #expect(throws: DataError.permissionDenied) {
            try await formulas.recordServiceAndStartPosa(proposal, for: elena, ids: ids, startedAt: start)
        }
        #expect(store.services["elena"]?.count == historyBefore + 1)
        #expect(store.timerStore?.timers.count == 1)
    }

    @Test func withoutNetworkThePosaStartsAndTheFormulaFollows() async throws {
        let (clients, formulas, store) = makeModels()
        store.isOffline = true
        let sofia = try #require(clients.client(id: "sofia"))
        let proposal = FormulaProposal(baseTone: sofia.tone, targetTone: "5.0", grey: .none, endsHealth: nil)
        let outcome = try await formulas.recordServiceAndStartPosa(
            proposal, for: sofia, ids: PosaRecordIDs(), startedAt: start, waitingAtMost: .milliseconds(50)
        )
        let pending = "Posa avviata: 30 min. La formula entra nella scheda di Sofia appena c'è connessione."
        #expect(outcome == .pending)
        #expect(store.timerStore?.timers.count == 1, "Il timer parte subito anche senza rete")
        #expect(clients.toast?.text == pending)

        store.reconnect()
        #expect(store.services["sofia"]?.count == 1)
        #expect(store.timerStore?.timers.count == 1)
        #expect(clients.toast?.text == pending, "La conferma che arriva dopo non mostra altri avvisi")
    }

    @Test func aLateRefusalIsShownAndUndoesEverything() async throws {
        let (clients, formulas, store) = makeModels()
        store.isOffline = true
        let sofia = try #require(clients.client(id: "sofia"))
        let proposal = FormulaProposal(baseTone: sofia.tone, targetTone: "5.0", grey: .none, endsHealth: nil)
        _ = try await formulas.recordServiceAndStartPosa(
            proposal, for: sofia, ids: PosaRecordIDs(), startedAt: start, waitingAtMost: .milliseconds(50)
        )

        store.rejection = .permissionDenied
        store.reconnect()
        #expect(clients.toast?.text == "Formula e posa di Sofia non salvate. Non hai il permesso per questa operazione.")
        #expect(store.services["sofia"]?.isEmpty ?? true)
        #expect(store.timerStore?.timers.isEmpty == true)
        #expect(clients.client(id: "sofia")?.lastServiceAt == nil)
        #expect(store.recordedFormulas.isEmpty)
    }

    @Test func invalidCodesAreRefusedBeforeWriting() async throws {
        let (clients, formulas, store) = makeModels()
        let giulia = try #require(clients.client(id: "giulia"))
        let proposal = FormulaProposal(baseTone: "6.3", targetTone: "6.3", grey: .none, endsHealth: nil)
        await #expect(throws: DataError.invalidData) {
            try await formulas.recordServiceAndStartPosa(
                proposal, for: giulia, ids: PosaRecordIDs(serviceID: "a/b", timerID: "t1"), startedAt: start
            )
        }
        #expect(store.recordedFormulas.isEmpty)
        #expect(store.timerStore?.timers.isEmpty == true)
    }

    @Test func posaCodesAreRandomAndSafe() {
        let first = PosaRecordIDs()
        let second = PosaRecordIDs()
        #expect(first.areValid && second.areValid)
        #expect(first.serviceID.count == 20)
        #expect(first != second)
        #expect(first.serviceID != first.timerID)
        #expect(!PosaRecordIDs(serviceID: "", timerID: "t1").areValid)
        #expect(!PosaRecordIDs(serviceID: "a/b", timerID: "t1").areValid)
    }
}
