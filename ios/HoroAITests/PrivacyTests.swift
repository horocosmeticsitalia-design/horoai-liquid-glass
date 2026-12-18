import Foundation
import Testing
@testable import HoroAI

@MainActor
struct PrivacyTests {
    private let user = AccountUser(uid: "uid-demo", email: "giulia@salone.it", displayName: "Giulia", isEmailVerified: true)

    private func readySession(privacy: FakePrivacyService) async -> AppSession {
        let session = AppSession(
            auth: FakeAuthService(user: user),
            salons: FakeSalonService(salons: ["uid-demo": "salon-demo"]),
            privacy: privacy
        )
        await session.apply(user)
        return session
    }

    @Test func deletingTheAccountAsksThePasswordFirst() async {
        let privacy = FakePrivacyService()
        let session = await readySession(privacy: privacy)
        await #expect(throws: PrivacyError.account(.invalidCredentials)) {
            try await session.deleteAccount(password: "sbagliata1")
        }
        #expect(!privacy.accountDeleted)
        #expect(session.state == .ready(salonID: "salon-demo"))
    }

    @Test func afterDeletingTheAccountTheAppSignsOut() async throws {
        let privacy = FakePrivacyService()
        let session = await readySession(privacy: privacy)
        try await session.deleteAccount(password: "segreta1")
        #expect(privacy.accountDeleted)
        #expect(session.state == .signedOut)
        #expect(session.user == nil)
    }

    @Test func ifTheServerRefusesNothingChangesOnThePhone() async {
        let privacy = FakePrivacyService()
        privacy.failure = .salonHasMembers
        let session = await readySession(privacy: privacy)
        await #expect(throws: PrivacyError.salonHasMembers) {
            try await session.deleteAccount(password: "segreta1")
        }
        #expect(session.state == .ready(salonID: "salon-demo"))
    }

    @Test func deletingAClientNeedsASalon() async throws {
        let privacy = FakePrivacyService()
        let outside = AppSession(auth: FakeAuthService(), salons: FakeSalonService(), privacy: privacy)
        await #expect(throws: PrivacyError.notAllowed) {
            try await outside.deleteClient(id: "giulia")
        }
        let session = await readySession(privacy: privacy)
        try await session.deleteClient(id: "giulia")
        #expect(privacy.deletedClients == ["giulia"])
    }

    @Test func serverErrorsBecomeClearMessages() {
        func functionsError(_ code: Int, reason: String? = nil) -> NSError {
            var info: [String: Any] = [:]
            if let reason { info["details"] = ["reason": reason] }
            return NSError(domain: "com.firebase.functions", code: code, userInfo: info)
        }
        #expect(FirebasePrivacyService.map(functionsError(7)) == .notAllowed)
        #expect(FirebasePrivacyService.map(functionsError(9, reason: "recent-login")) == .recentLoginRequired)
        #expect(FirebasePrivacyService.map(functionsError(9, reason: "salon-has-members")) == .salonHasMembers)
        #expect(FirebasePrivacyService.map(functionsError(14)) == .network)
        #expect(FirebasePrivacyService.map(NSError(domain: NSURLErrorDomain, code: -1009)) == .network)
    }

    @Test func exportContainsTheWholeCardAndHistory() throws {
        let client = try #require(FakeClientStore.sampleClients.first { $0.id == "giulia" })
        let services = FakeClientStore.sampleServices["giulia"] ?? []
        let export = ClientExport(client: client, services: services, exportedAt: Date(timeIntervalSince1970: 0))
        let json = try #require(try JSONSerialization.jsonObject(with: export.data) as? [String: Any])
        #expect(json["format"] as? String == "horo-ai-cliente-v1")
        let card = try #require(json["client"] as? [String: Any])
        #expect(card["firstName"] as? String == "Giulia")
        #expect(card["tone"] as? String == "6.3")
        #expect(card["notes"] as? String == client.notes)
        #expect((json["services"] as? [Any])?.count == services.count)
        #expect(export.fileName == "Horo AI - Giulia Rinaldi.json")
    }

    @Test func exportFileNameHasNoDangerousCharacters() {
        #expect(ClientExport.safeFileName("Horo AI - A/B:C?.json") == "Horo AI - ABC.json")
    }
}
