import Foundation
import Testing
@testable import HoroAI

struct ClientValidationTests {
    @Test func nameNeedsFirstAndLastName() {
        #expect(ClientValidation.splitName("Laura") == nil)
        #expect(ClientValidation.splitName("   ") == nil)
        let name = ClientValidation.splitName("  laura   de  santis ")
        #expect(name?.first == "laura")
        #expect(name?.last == "de santis")
    }

    @Test func nameRespectsServerLimits() {
        #expect(ClientValidation.splitName(String(repeating: "a", count: 61) + " Rossi") == nil)
        #expect(ClientValidation.splitName(String(repeating: "a", count: 60) + " Rossi") != nil)
    }

    @Test(arguments: ["", "+39 333 1234567", "0331 123456", "333444555"])
    func validPhones(_ phone: String) {
        #expect(ClientValidation.isValidPhone(phone))
    }

    @Test(arguments: ["chiamami", "12345", "+39-333-1234567", "+39 333 1234567 8888 9999"])
    func invalidPhones(_ phone: String) {
        #expect(!ClientValidation.isValidPhone(phone))
    }

    @Test func draftNeedsDataConsent() {
        var draft = ClientDraft(fullName: "Laura Bruno")
        #expect(ClientValidation.problems(in: draft) == [.dataConsent])
        draft.dataConsent = true
        #expect(ClientValidation.problems(in: draft).isEmpty)
        draft.notes = String(repeating: "x", count: 1001)
        #expect(ClientValidation.problems(in: draft) == [.notes])
    }

    @Test(arguments: ["6.3", "9.03", "10.1"])
    func validToneCodes(_ code: String) {
        #expect(HairTone.isValidCode(code))
    }

    @Test(arguments: ["biondo", "6", "6.", "123.4", "6,3"])
    func invalidToneCodes(_ code: String) {
        #expect(!HairTone.isValidCode(code))
    }

    @Test func catalogTonesAreAllValid() {
        #expect(HairTone.catalog.allSatisfy { HairTone.isValidCode($0.code) })
    }
}

struct HairHealthTests {
    @Test func scoreIsTheRoundedAverage() {
        #expect(HairHealth(roots: 88, lengths: 74, ends: 55).score == 72)
    }

    @Test func statusThresholdsMatchTheDesign() {
        #expect(HealthStatus(value: 70) == .healthy)
        #expect(HealthStatus(value: 69) == .sensitized)
        #expect(HealthStatus(value: 45) == .sensitized)
        #expect(HealthStatus(value: 44) == .damaged)
    }

    @Test func adviceFocusesOnTheWeakestZone() {
        #expect(HairHealth(roots: 90, lengths: 88, ends: 30).advice.hasPrefix("Punte danneggiate"))
        #expect(HairHealth(roots: 90, lengths: 80, ends: 60).advice.hasPrefix("Punte sensibilizzate"))
        #expect(HairHealth(roots: 90, lengths: 88, ends: 84).advice.hasPrefix("Capello in salute"))
    }
}

@MainActor
struct ClientsModelTests {
    private func makeModel(_ clients: [Client] = FakeClientStore.sampleClients) -> (ClientsModel, FakeClientStore) {
        let store = FakeClientStore(clients: clients)
        let model = ClientsModel(store: store, salonID: "s1", uid: "u1")
        model.start()
        return (model, store)
    }

    @Test func listIsAlphabeticalAndSearchable() {
        let (model, _) = makeModel()
        #expect(model.clients(matching: "", filter: .all).map(\.firstName) == ["Chiara", "Elena", "Giulia", "Sofia"])
        #expect(model.clients(matching: "rinal", filter: .all).map(\.firstName) == ["Giulia"])
    }

    @Test func filtersTodayAndRecall() {
        let (model, _) = makeModel()
        #expect(model.clients(matching: "", filter: .today).map(\.firstName) == ["Giulia"])
        #expect(model.clients(matching: "", filter: .recall).map(\.firstName) == ["Elena"])
    }

    @Test func recallCanBeUndone() throws {
        let (model, _) = makeModel()
        let giulia = try #require(model.client(id: "giulia"))
        model.setRecall(true, for: giulia)
        #expect(model.client(id: "giulia")?.recall == true)
        let undo = try #require(model.toast?.undo)
        undo()
        #expect(model.client(id: "giulia")?.recall == false)
    }

    @Test func addingAClientShowsItAtOnce() throws {
        let (model, _) = makeModel([])
        let draft = ClientDraft(fullName: "Laura Bruno", phone: " +39 333  1234567 ", tone: "7.3", dataConsent: true, photoConsent: false, notes: "  Cute sensibile ")
        let id = try model.add(draft)
        let laura = try #require(model.client(id: id))
        #expect(laura.fullName == "Laura Bruno")
        #expect(laura.phone == "+39 333 1234567")
        #expect(laura.notes == "Cute sensibile")
        #expect(laura.health == nil)
        #expect(model.toast?.text == "Laura Bruno aggiunta alle clienti.")
    }

    @Test func invalidDraftIsRefusedBeforeTheServer() {
        let (model, _) = makeModel([])
        #expect(throws: DataError.invalidData) {
            try model.add(ClientDraft(fullName: "Laura Bruno"))
        }
    }

    @Test func serverRejectionIsShown() {
        let (model, store) = makeModel()
        store.rejection = .permissionDenied
        guard let giulia = model.client(id: "giulia") else { return }
        model.setRecall(true, for: giulia, undoable: false)
        #expect(model.toast?.text == DataError.permissionDenied.message)
    }

    @Test func initialsUseFirstAndLastWord() {
        let client = Client(
            id: "x", firstName: "laura", lastName: "de santis", tone: "6.3", health: nil,
            consents: ClientConsents(data: true, photos: false), phone: nil, notes: nil,
            lastServiceAt: nil, recall: false, createdAt: nil
        )
        #expect(client.initials == "LS")
    }
}

struct ServiceRecordTests {
    private func record(_ colors: [String], grams: [Int?] = [], oxidantGrams: Int? = nil) -> ServiceRecord {
        ServiceRecord(
            id: "s", type: .color, date: .now, colors: colors, colorGrams: grams,
            oxidantVol: 20, oxidantGrams: oxidantGrams, minutes: 30, outcome: nil, notes: nil
        )
    }

    @Test func showsTheRecordedGrams() {
        #expect(record(["6.3", "6.0"], grams: [20, 20], oxidantGrams: 60).formulaSummary == "6.3 (20 g) + 6.0 (20 g) · 20 vol (60 g)")
    }

    @Test func neverInventsMissingGrams() {
        #expect(record(["6.3", "6.0"]).formulaSummary == "6.3 + 6.0 · 20 vol", "Servizi vecchi: solo i toni")
        #expect(record(["6.3", "6.0"], grams: [20, nil]).formulaSummary == "6.3 (20 g) + 6.0 · 20 vol")
        #expect(record(["6.3"], oxidantGrams: 60).formulaSummary == "6.3 · 20 vol (60 g)")
        #expect(record([]).formulaSummary == "20 vol")
    }
}
