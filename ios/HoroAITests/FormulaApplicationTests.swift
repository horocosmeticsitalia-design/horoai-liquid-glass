import Foundation
import Testing
@testable import HoroAI

/// Formula prevista (A1) e formula applicata davvero: stati, regole, differenze e storico.
struct FormulaApplicationRulesTests {
    private static let planned = Formula(
        colors: [ColorPortion(tone: "6.3", grams: 20), ColorPortion(tone: "6.0", grams: 20)],
        oxidantVol: 20, oxidantGrams: 60, minutes: 35
    )

    private static func visit(
        grams: [Int?] = [20, 20],
        oxidantGrams: Int? = 60,
        application: FormulaApplication? = nil,
        date: Date = .now
    ) -> ServiceRecord {
        ServiceRecord(
            id: "v1", type: .color, date: date, colors: ["6.3", "6.0"], colorGrams: grams,
            oxidantVol: 20, oxidantGrams: oxidantGrams, minutes: 35, outcome: nil, notes: nil,
            createdBy: "u2", application: application
        )
    }

    private static let modified = FormulaApplication(
        kind: .modified, colorGrams: [20, 30], oxidantGrams: 75, reason: "Serviva più prodotto",
        appliedBy: "u2", appliedAt: .now
    )
    private static let draft = FormulaApplication(
        kind: .draft, colorGrams: [25, 20], oxidantGrams: 70, draftBy: "u2", draftAt: .now
    )

    @Test func eachStateHasItsOwnName() {
        #expect(Self.visit().applicationStatus == .notConfirmed)
        #expect(Self.visit(application: FormulaApplication(kind: .unchanged)).applicationStatus == .applied)
        #expect(Self.visit(application: Self.modified).applicationStatus == .modified)
        #expect(Self.visit(application: Self.draft).applicationStatus == .toComplete)
        #expect(ApplicationStatus.notConfirmed.title == "Applicazione non confermata")
        #expect(ApplicationStatus.applied.title == "Formula applicata")
        #expect(ApplicationStatus.modified.title == "Formula modificata")
        #expect(ApplicationStatus.toComplete.title == "Variazione da completare")
    }

    @Test func oldVisitsWithoutGramsStayNotConfirmed() {
        let old = Self.visit(grams: [], oxidantGrams: nil)
        #expect(old.plannedFormula == nil, "Senza grammi non c'è un punto di partenza certo")
        #expect(old.applicationStatus == .notConfirmed)
        #expect(!ApplicationRules.canRecord(on: old, uid: "u1", isOwner: true))
        #expect(Self.visit(grams: [20, nil]).plannedFormula == nil, "Un colore senza grammi basta a fermarsi")
        #expect(Self.visit(oxidantGrams: nil).plannedFormula == nil)
        #expect(Self.visit().plannedFormula == Self.planned)
    }

    @Test func confirmationsAreFinalAndADraftBelongsToItsAuthorOrTheOwner() {
        #expect(ApplicationRules.canRecord(on: Self.visit(), uid: "u1", isOwner: false))
        #expect(!ApplicationRules.canRecord(on: Self.visit(), uid: nil, isOwner: true), "Senza accesso niente")

        let applied = Self.visit(application: FormulaApplication(kind: .unchanged, appliedBy: "u2", appliedAt: .now))
        #expect(!ApplicationRules.canRecord(on: applied, uid: "u2", isOwner: true), "Definitiva, anche per il titolare")
        #expect(!ApplicationRules.canRecord(on: Self.visit(application: Self.modified), uid: "u2", isOwner: true))

        let draft = Self.visit(application: Self.draft)
        #expect(ApplicationRules.canRecord(on: draft, uid: "u2", isOwner: false), "Chi l'ha salvata la completa")
        #expect(ApplicationRules.canRecord(on: draft, uid: "u1", isOwner: true), "Il titolare la completa")
        #expect(!ApplicationRules.canRecord(on: draft, uid: "u3", isOwner: false), "Un'altra persona no")
    }

    @Test func aVariantMustDifferFromThePlanAndStayInRange() {
        let plan = Self.planned
        #expect(ApplicationRules.isValidVariant(of: plan, colorGrams: [20, 30], oxidantGrams: 60))
        #expect(ApplicationRules.isValidVariant(of: plan, colorGrams: [20, 20], oxidantGrams: 75), "Anche solo l'ossidante")
        #expect(!ApplicationRules.isValidVariant(of: plan, colorGrams: [20, 20], oxidantGrams: 60), "Uguale alla prevista")
        #expect(!ApplicationRules.isValidVariant(of: plan, colorGrams: [30], oxidantGrams: 60), "Un valore per ogni colore")
        #expect(!ApplicationRules.isValidVariant(of: plan, colorGrams: [20, 30, 10], oxidantGrams: 60))
        #expect(!ApplicationRules.isValidVariant(of: plan, colorGrams: [0, 30], oxidantGrams: 60))
        #expect(!ApplicationRules.isValidVariant(of: plan, colorGrams: [20, 301], oxidantGrams: 60))
        #expect(!ApplicationRules.isValidVariant(of: plan, colorGrams: [20, 30], oxidantGrams: 501))
        #expect(!ApplicationRules.isValidVariant(of: plan, colorGrams: [20, 30], oxidantGrams: -5))
    }

    @Test func theReasonIsNeededToConfirmAndCountedLikeOnTheServer() {
        let plan = Self.planned
        #expect(ApplicationRules.isValid(.unchanged, for: plan))
        #expect(ApplicationRules.isValid(.modified(colorGrams: [20, 30], oxidantGrams: 60, reason: "Serviva più prodotto"), for: plan))
        #expect(!ApplicationRules.isValid(.modified(colorGrams: [20, 30], oxidantGrams: 60, reason: ""), for: plan))
        #expect(!ApplicationRules.isValid(.modified(colorGrams: [20, 30], oxidantGrams: 60, reason: " Motivo "), for: plan), "Si manda già ripulito")
        #expect(ApplicationRules.isValid(.modified(colorGrams: [20, 30], oxidantGrams: 60, reason: String(repeating: "a", count: 300)), for: plan))
        #expect(!ApplicationRules.isValid(.modified(colorGrams: [20, 30], oxidantGrams: 60, reason: String(repeating: "a", count: 301)), for: plan))
        #expect(ApplicationRules.isValid(.draft(colorGrams: [20, 30], oxidantGrams: 60, reason: nil), for: plan), "La bozza può non avere il motivo")
        #expect(!ApplicationRules.isValid(.draft(colorGrams: [20, 20], oxidantGrams: 60, reason: nil), for: plan))
        #expect(!ApplicationRules.isValid(.draft(colorGrams: [20, 30], oxidantGrams: 60, reason: ""), for: plan))

        #expect(ApplicationRules.normalizedReason("  Serviva più prodotto \n") == "Serviva più prodotto")
        #expect(ApplicationRules.normalizedReason(" \n ") == nil)
        // Una lettera con l'accento scritto a parte vale due caratteri, come per il server.
        #expect(ApplicationRules.isValidReasonLength(String(repeating: "e\u{300}", count: 150)))
        #expect(!ApplicationRules.isValidReasonLength(String(repeating: "e\u{300}", count: 151)))
    }

    @Test func theDifferencesShowOnlyWhatChanged() {
        let variation = FormulaVariation(planned: Self.planned, colorGrams: [20, 30], oxidantGrams: 75)
        #expect(variation.components.count == 3, "Due colori e l'ossidante")
        #expect(variation.changes.map(\.name) == ["6.0", "Ossidante 20 vol"])
        #expect(variation.summary == "6.0 +10 g · Ossidante 20 vol +15 g")
        #expect(FormulaVariation(planned: Self.planned, colorGrams: [15, 20], oxidantGrams: 60).summary == "6.3 −5 g")
        #expect(FormulaVariation(planned: Self.planned, colorGrams: [20, 20], oxidantGrams: 60).isEmpty)
        #expect(FormulaVariation.signedGrams(0) == "0 g")
        #expect(FormulaVariation.spokenDifference(10) == "10 grammi in più")
        #expect(FormulaVariation.spokenDifference(-5) == "5 grammi in meno")
        #expect(FormulaVariation.spokenDifference(0) == "come previsto")
    }

    @Test func theHistoryShowsTheFormulaReallyUsedOnlyOnceConfirmed() {
        let modified = Self.visit(application: Self.modified)
        #expect(modified.historySummary == "6.3 (20 g) + 6.0 (30 g) · 20 vol (75 g)")
        #expect(modified.formulaSummary == "6.3 (20 g) + 6.0 (20 g) · 20 vol (60 g)", "La prevista resta com'era")
        #expect(modified.plannedFormula == Self.planned)
        #expect(modified.appliedFormula?.colors.map(\.grams) == [20, 30])
        #expect(modified.appliedFormula?.colors.map(\.tone) == ["6.3", "6.0"], "Toni, volumi e tempi restano quelli previsti")
        #expect(modified.appliedFormula?.minutes == 35)

        let draft = Self.visit(application: Self.draft)
        #expect(draft.historySummary == draft.formulaSummary, "Finché non è confermata, lo storico mostra la prevista")
        #expect(draft.variation?.summary == "6.3 +5 g · Ossidante 20 vol +10 g")

        let applied = Self.visit(application: FormulaApplication(kind: .unchanged, appliedBy: "u2", appliedAt: .now))
        #expect(applied.historySummary == applied.formulaSummary)
        #expect(applied.variation == nil)
    }

    @Test func incompleteDataIsNeverFilledIn() {
        let broken = Self.visit(application: FormulaApplication(kind: .modified, colorGrams: [30], oxidantGrams: 75, reason: "x"))
        #expect(broken.appliedFormula == nil)
        #expect(broken.variation == nil)
        #expect(broken.historySummary == broken.formulaSummary)
        #expect(broken.applicationStatus == .modified, "Lo stato resta quello registrato")
    }

    @Test func aConfirmationOnAnotherDayIsMarked() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Rome") ?? .current
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        let sameDay = Self.visit(application: FormulaApplication(kind: .unchanged, appliedAt: day.addingTimeInterval(3600)), date: day)
        let nextDay = Self.visit(application: FormulaApplication(kind: .unchanged, appliedAt: day.addingTimeInterval(86400)), date: day)
        #expect(!sameDay.isConfirmedAfterVisit(calendar: calendar))
        #expect(nextDay.isConfirmedAfterVisit(calendar: calendar))
        #expect(!Self.visit(date: day).isConfirmedAfterVisit(calendar: calendar))
    }
}

/// Registrazione dal telefono, con l'archivio finto che si comporta come le regole del database.
struct FormulaApplicationModelTests {
    private func makeModel(uid: String = "u1", store: FakeClientStore = FakeClientStore()) -> (ClientsModel, FakeClientStore) {
        let model = ClientsModel(store: store, salonID: "s1", uid: uid)
        model.start()
        return (model, store)
    }

    private func visit(_ id: String, of clientID: String, in store: FakeClientStore) throws -> ServiceRecord {
        try #require(store.services[clientID]?.first { $0.id == id })
    }

    private func totalVisits(in store: FakeClientStore) -> Int {
        store.services.values.map(\.count).reduce(0, +)
    }

    @Test func confirmingThePlannedFormulaKeepsItAndIsFinal() async throws {
        let (model, store) = makeModel()
        let visitsBefore = totalVisits(in: store)
        let before = try visit("s1", of: "giulia", in: store)
        #expect(before.applicationStatus == .notConfirmed)

        let outcome = try await model.recordApplication(.unchanged, on: before, clientID: "giulia", isOwner: false)
        #expect(outcome == .saved)
        let after = try visit("s1", of: "giulia", in: store)
        #expect(after.applicationStatus == .applied)
        #expect(after.application?.appliedBy == "u1")
        #expect(after.application?.appliedAt != nil)
        #expect(after.plannedFormula == before.plannedFormula, "La formula prevista non cambia")
        #expect(totalVisits(in: store) == visitsBefore)

        await #expect(throws: DataError.permissionDenied) {
            try await model.recordApplication(.unchanged, on: after, clientID: "giulia", isOwner: true)
        }
        #expect(store.recordedApplications == [.unchanged])
    }

    @Test func aScreenLeftOpenCannotOverwriteAConfirmation() async throws {
        let (model, store) = makeModel()
        let stale = try visit("s1", of: "giulia", in: store)
        _ = try await model.recordApplication(.unchanged, on: stale, clientID: "giulia", isOwner: false)
        // Un altro telefono mostrava ancora "da confermare": decide il server, e rifiuta.
        await #expect(throws: DataError.permissionDenied) {
            try await model.recordApplication(
                .modified(colorGrams: [45], oxidantGrams: 60, reason: "Serviva più prodotto"),
                on: stale, clientID: "giulia", isOwner: true
            )
        }
        #expect(try visit("s1", of: "giulia", in: store).applicationStatus == .applied)
    }

    @Test func aConfirmedVariantSitsNextToThePlannedFormulaAndCountsOnce() async throws {
        let (model, store) = makeModel()
        let visitsBefore = totalVisits(in: store)
        let planned = try visit("s1", of: "giulia", in: store)
        let change = ApplicationChange.modified(colorGrams: [50], oxidantGrams: 75, reason: "Serviva più prodotto")
        #expect(try await model.recordApplication(change, on: planned, clientID: "giulia", isOwner: false) == .saved)

        let after = try visit("s1", of: "giulia", in: store)
        #expect(after.applicationStatus == .modified)
        #expect(after.colorGrams == [40], "A1 resta com'era")
        #expect(after.oxidantGrams == 60)
        #expect(after.application?.colorGrams == [50])
        #expect(after.application?.oxidantGrams == 75)
        #expect(after.application?.reason == "Serviva più prodotto")
        #expect(after.application?.appliedBy == "u1")
        #expect(after.historySummary == "6.3 (50 g) · 20 vol (75 g)")

        // In Andamento la visita resta una sola.
        #expect(totalVisits(in: store) == visitsBefore)
        let activity = ActivityBox()
        let token = store.observeSalonServices(salonID: "s1", since: .distantPast) { result in
            if case .success(let list) = result { activity.list = list }
        }
        #expect(activity.list.count == visitsBefore)
        #expect(activity.list.filter { $0.id == "s1" }.count == 1)
        #expect(activity.list.first { $0.id == "s1" }?.tones == ["6.3"], "I toni restano quelli previsti")
        token.cancel()
    }

    @Test func aDraftIsCompletedOnlyByItsAuthorOrTheOwner() async throws {
        // Elena: variazione da completare salvata da Marta. Giulia (uid-demo) è la titolare.
        let store = FakeClientStore()
        let (marta, _) = makeModel(uid: "uid-marta", store: store)
        let (colleague, _) = makeModel(uid: "u3", store: store)
        let (owner, _) = makeModel(uid: "uid-demo", store: store)
        let draft = try visit("s6", of: "elena", in: store)
        #expect(draft.applicationStatus == .toComplete)
        #expect(marta.canRecordApplication(on: draft, isOwner: false))
        #expect(!colleague.canRecordApplication(on: draft, isOwner: false))

        await #expect(throws: DataError.permissionDenied) {
            try await colleague.recordApplication(.unchanged, on: draft, clientID: "elena", isOwner: false)
        }
        // Anche se il telefono si dichiara titolare, decide il server.
        await #expect(throws: DataError.permissionDenied) {
            try await colleague.recordApplication(.unchanged, on: draft, clientID: "elena", isOwner: true)
        }

        let done = ApplicationChange.modified(colorGrams: [25, 20], oxidantGrams: 70, reason: "Più capelli bianchi del previsto")
        #expect(try await owner.recordApplication(done, on: draft, clientID: "elena", isOwner: true) == .saved)
        let after = try visit("s6", of: "elena", in: store)
        #expect(after.applicationStatus == .modified)
        #expect(after.application?.draftBy == "uid-marta", "Resta chi aveva salvato la variazione")
        #expect(after.application?.draftAt == draft.application?.draftAt)
        #expect(after.application?.appliedBy == "uid-demo")
        #expect(!marta.canRecordApplication(on: after, isOwner: false))
    }

    @Test func theAuthorCanSaveAgainOrConfirmThePlannedFormula() async throws {
        let (marta, store) = makeModel(uid: "uid-marta")
        let draft = try visit("s6", of: "elena", in: store)
        let again = ApplicationChange.draft(colorGrams: [30, 20], oxidantGrams: 70, reason: nil)
        #expect(try await marta.recordApplication(again, on: draft, clientID: "elena", isOwner: false) == .saved)
        let saved = try visit("s6", of: "elena", in: store)
        #expect(saved.application?.colorGrams == [30, 20])
        #expect(saved.application?.draftBy == "uid-marta")
        #expect(saved.applicationStatus == .toComplete)

        #expect(try await marta.recordApplication(.unchanged, on: saved, clientID: "elena", isOwner: false) == .saved)
        let applied = try visit("s6", of: "elena", in: store)
        #expect(applied.applicationStatus == .applied)
        #expect(applied.application?.colorGrams == [], "La variazione non confermata non resta")
        #expect(applied.application?.draftBy == nil)
    }

    @Test func invalidRecordsAreRefusedBeforeWriting() async throws {
        let (model, store) = makeModel()
        let planned = try visit("s1", of: "giulia", in: store)
        await #expect(throws: DataError.invalidData) {
            try await model.recordApplication(
                .modified(colorGrams: [40], oxidantGrams: 60, reason: "Uguale"), on: planned, clientID: "giulia", isOwner: false
            )
        }
        await #expect(throws: DataError.invalidData) {
            try await model.recordApplication(
                .modified(colorGrams: [50], oxidantGrams: 60, reason: ""), on: planned, clientID: "giulia", isOwner: false
            )
        }
        let old = try visit("s3", of: "giulia", in: store)
        await #expect(throws: DataError.permissionDenied) {
            try await model.recordApplication(.unchanged, on: old, clientID: "giulia", isOwner: true)
        }
        #expect(store.recordedApplications.isEmpty)
        #expect(try visit("s1", of: "giulia", in: store).application == nil)
    }

    @Test func anImmediateRefusalChangesNothing() async throws {
        let (model, store) = makeModel()
        store.rejection = .permissionDenied
        let planned = try visit("s1", of: "giulia", in: store)
        await #expect(throws: DataError.permissionDenied) {
            try await model.recordApplication(.unchanged, on: planned, clientID: "giulia", isOwner: false)
        }
        #expect(try visit("s1", of: "giulia", in: store).application == nil)
        #expect(store.recordedApplications.isEmpty)
        #expect(model.toast == nil, "L'errore si mostra nella schermata, non come avviso")
    }

    @Test func withoutNetworkTheRecordStaysOnThePhoneAndFollows() async throws {
        let (model, store) = makeModel()
        store.isOffline = true
        let planned = try visit("s1", of: "giulia", in: store)
        let outcome = try await model.recordApplication(
            .unchanged, on: planned, clientID: "giulia", isOwner: false, waitingAtMost: .milliseconds(50)
        )
        #expect(outcome == .pending)
        #expect(try visit("s1", of: "giulia", in: store).applicationStatus == .applied, "Lo storico cambia subito")

        store.reconnect()
        #expect(try visit("s1", of: "giulia", in: store).applicationStatus == .applied)
        #expect(store.recordedApplications == [.unchanged])
        #expect(model.toast == nil)
    }

    @Test func aLateRefusalIsShownAndTheHistoryGoesBack() async throws {
        let (model, store) = makeModel()
        store.isOffline = true
        let planned = try visit("s1", of: "giulia", in: store)
        let change = ApplicationChange.modified(colorGrams: [50], oxidantGrams: 60, reason: "Serviva più prodotto")
        _ = try await model.recordApplication(change, on: planned, clientID: "giulia", isOwner: false, waitingAtMost: .milliseconds(50))

        store.rejection = .permissionDenied
        store.reconnect()
        #expect(model.toast?.text == "Formula usata con Giulia non registrata. Non hai il permesso per questa operazione.")
        let after = try visit("s1", of: "giulia", in: store)
        #expect(after.application == nil)
        #expect(after.applicationStatus == .notConfirmed)
        #expect(store.recordedApplications.isEmpty)
    }
}

/// Servizi del salone ricevuti da Andamento, per i test.
private final class ActivityBox {
    var list: [ServiceActivity] = []
}

/// Esportazione dei dati della cliente con la formula applicata.
struct FormulaApplicationExportTests {
    @Test func theExportSaysHowTheFormulaWasAppliedWithoutTeamCodes() throws {
        let client = try #require(FakeClientStore.sampleClients.first { $0.id == "giulia" })
        let services = FakeClientStore.sampleServices["giulia"] ?? []
        let export = ClientExport(client: client, services: services, exportedAt: Date(timeIntervalSince1970: 0))
        let json = try #require(try JSONSerialization.jsonObject(with: export.data) as? [String: Any])
        let list = try #require(json["services"] as? [[String: Any]])
        #expect(list.count == services.count)

        let modified = try #require(list.first { ($0["application"] as? [String: Any])?["status"] as? String == "modified" })
        let application = try #require(modified["application"] as? [String: Any])
        #expect(application["reason"] as? String == "Più capelli bianchi del previsto sulle tempie.")
        #expect(application["confirmedAt"] is String)
        #expect(Set(application.keys) == ["status", "reason", "confirmedAt"], "Niente grammi e niente codici della squadra")
        #expect(list.filter { $0["application"] == nil }.count == 2, "Le visite non confermate restano senza")

        let text = String(decoding: export.data, as: UTF8.self)
        #expect(!text.contains("uid-"), "Nessun codice di chi ha lavorato")
    }
}
