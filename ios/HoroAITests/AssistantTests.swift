import Foundation
import Testing
@testable import HoroAI

@MainActor
struct AssistantTests {
    private let giulia = Client(
        id: "giulia", firstName: "Giulia", lastName: "Rinaldi", tone: "6.3",
        health: HairHealth(roots: 80, lengths: 64, ends: 41),
        consents: ClientConsents(data: true, photos: false),
        phone: "+39 333 1234567", notes: "Allergia al PPD",
        lastServiceAt: nil, recall: false, createdAt: nil
    )

    @Test func fromTheClientOnlyTechnicalDataLeaves() throws {
        let context = AssistantContext(client: giulia)
        #expect(context == AssistantContext(tone: "6.3", healthRoots: 80, healthLengths: 64, healthEnds: 41))
        let json = String(decoding: try JSONEncoder().encode(context), as: UTF8.self)
        #expect(!json.contains("Giulia"))
        #expect(!json.contains("333"))
        #expect(!json.contains("PPD"))
    }

    @Test func toneLeavesOnlyIfWrittenLikeTheServerExpects() {
        #expect(AssistantContext.isValidTone("6.3"))
        #expect(AssistantContext.isValidTone("10"))
        #expect(AssistantContext.isValidTone("9.01"))
        #expect(!AssistantContext.isValidTone("biondo"))
        #expect(!AssistantContext.isValidTone("11.1"))
        #expect(!AssistantContext.isValidTone(""))
    }

    @Test func suggestionWithClientShowsTheNameButNeverSendsIt() async throws {
        let service = FakeAssistantService()
        service.delay = .zero
        let model = AssistantModel(service: service, salonID: "salon-demo", client: giulia)
        let formula = try #require(model.suggestions.first)
        #expect(formula.title == "Formula per Giulia")
        #expect(!formula.prompt.contains("Giulia"))
        #expect(model.suggestions.contains { $0.title == "Come trattare le punte al 41%" })

        model.ask(formula)
        while model.isWaiting { await Task.yield() }

        let request = try #require(service.requests.first)
        #expect(!request.message.contains("Giulia"))
        #expect(request.context?.tone == "6.3")
        #expect(request.salonId == "salon-demo")
        #expect(model.messages.map(\.role) == [.user, .assistant])
        #expect(model.messages.first?.text == "Formula per Giulia")
    }

    @Test func historySendsCompletePairsOnly() async {
        let service = FakeAssistantService()
        service.delay = .zero
        let model = AssistantModel(service: service, salonID: "salon-demo", client: nil)
        for question in ["Prima", "Seconda", "Terza", "Quarta", "Quinta", "Sesta"] {
            model.draft = question
            model.send()
            while model.isWaiting { await Task.yield() }
        }
        let last = service.requests.last
        #expect(last?.message == "Sesta")
        #expect(last?.history.count == 8)
        // Cinque coppie complete, ne partono solo le ultime quattro: la prima resta sul telefono.
        #expect(last?.history.first == AssistantTurn(role: .user, text: "Seconda"))
        #expect(last?.history.map(\.role) == [.user, .assistant, .user, .assistant, .user, .assistant, .user, .assistant])
    }

    @Test func failedQuestionGoesBackIntoTheField() async {
        let model = AssistantModel(service: FailingAssistant(), salonID: "salon-demo", client: nil)
        model.draft = "  Neutralizza il giallo  "
        model.send()
        #expect(model.draft.isEmpty)
        while model.isWaiting { await Task.yield() }
        #expect(model.messages.isEmpty)
        #expect(model.draft == "Neutralizza il giallo")
        #expect(model.error == .dailyLimit)
    }

    @Test func emptyOrTooLongQuestionsDoNotLeave() {
        let service = FakeAssistantService()
        let model = AssistantModel(service: service, salonID: "salon-demo", client: nil)
        model.draft = "   "
        #expect(!model.canSend)
        model.draft = String(repeating: "a", count: AssistantLimits.messageMax + 1)
        model.send()
        #expect(model.error == .invalidQuestion)
        #expect(service.requests.isEmpty)
    }

    @Test func serverErrorsBecomeClearMessages() {
        func functionsError(_ code: Int, reason: String? = nil) -> NSError {
            var info: [String: Any] = [:]
            if let reason { info["details"] = ["reason": reason] }
            return NSError(domain: "com.firebase.functions", code: code, userInfo: info)
        }
        #expect(FirebaseAssistantService.map(functionsError(8)) == .dailyLimit)
        #expect(FirebaseAssistantService.map(functionsError(3, reason: "personal-data")) == .personalData)
        #expect(FirebaseAssistantService.map(functionsError(3, reason: "invalid")) == .invalidQuestion)
        #expect(FirebaseAssistantService.map(functionsError(7)) == .notAllowed)
        #expect(FirebaseAssistantService.map(functionsError(9)) == .refused)
        #expect(FirebaseAssistantService.map(functionsError(14)) == .unavailable)
        #expect(FirebaseAssistantService.map(NSError(domain: NSURLErrorDomain, code: -1009)) == .network)
    }
}

private final class FailingAssistant: AssistantService {
    func ask(_ request: AssistantRequest) async throws(AssistantError) -> AssistantReply {
        throw .dailyLimit
    }
}
