import Foundation
import Testing
@testable import HoroAI

@MainActor
struct TeamTests {
    private let newcomer = AccountUser(uid: "uid-new", email: "marta@salone.it", displayName: "Marta", isEmailVerified: true)

    @Test func codesAreAcceptedWithSpacesDashesAndLowercase() {
        #expect(TeamCode.normalized(" k7mpq-r2xwz ") == "K7MPQR2XWZ")
        #expect(TeamCode.isComplete("k7mpq r2xwz"))
        #expect(!TeamCode.isComplete("K7MPQ"))
        #expect(TeamInvite(code: "K7MPQR2XWZ", expiresAt: .now).formattedCode == "K7MPQ-R2XWZ")
    }

    @Test func aNewcomerEntersTheSalonWithTheRightCode() async throws {
        let team = FakeTeamService()
        let session = AppSession(auth: FakeAuthService(user: newcomer), salons: FakeSalonService(), team: team)
        await session.apply(newcomer)
        #expect(session.state == .settingUpSalon)

        await #expect(throws: TeamError.invalidCode) {
            try await session.joinSalon(code: "AAAAA-BBBBB")
        }
        #expect(session.state == .settingUpSalon)

        try await session.joinSalon(code: "k7mpq-r2xwz")
        #expect(session.state == .ready(salonID: "salon-team"))
    }

    @Test func whoIsAlreadyInASalonCannotUseACode() async {
        let user = AccountUser(uid: "uid-demo", email: "giulia@salone.it", displayName: "Giulia", isEmailVerified: true)
        let session = AppSession(auth: FakeAuthService(user: user), salons: FakeSalonService(salons: ["uid-demo": "salon-demo"]), team: FakeTeamService())
        await session.apply(user)
        await #expect(throws: TeamError.notAllowed) {
            try await session.joinSalon(code: "K7MPQR2XWZ")
        }
        #expect(session.state == .ready(salonID: "salon-demo"))
    }

    @Test func invitesAndRemovalsNeedAnOpenSalon() async throws {
        let team = FakeTeamService()
        let outside = AppSession(auth: FakeAuthService(), salons: FakeSalonService(), team: team)
        await #expect(throws: TeamError.notAllowed) {
            _ = try await outside.createInvite(jobRole: .colorist)
        }

        let user = AccountUser(uid: "uid-demo", email: "giulia@salone.it", displayName: "Giulia", isEmailVerified: true)
        let session = AppSession(auth: FakeAuthService(user: user), salons: FakeSalonService(salons: ["uid-demo": "salon-demo"]), team: team)
        await session.apply(user)
        let invite = try await session.createInvite(jobRole: .collaborator)
        #expect(invite.code == "K7MPQR2XWZ")
        #expect(team.invites == [.collaborator])
        try await session.removeMember(uid: "uid-marta")
        #expect(try await session.teamMembers().map(\.id) == ["uid-demo"])
    }

    @Test func serverErrorsBecomeClearMessages() {
        func functionsError(_ code: Int, reason: String? = nil) -> NSError {
            var info: [String: Any] = [:]
            if let reason { info["details"] = ["reason": reason] }
            return NSError(domain: "com.firebase.functions", code: code, userInfo: info)
        }
        #expect(FirebaseTeamService.map(functionsError(5, reason: "invalid-code")) == .invalidCode)
        #expect(FirebaseTeamService.map(functionsError(8, reason: "too-many-attempts")) == .tooManyAttempts)
        #expect(FirebaseTeamService.map(functionsError(9, reason: "already-member")) == .alreadyMember)
        #expect(FirebaseTeamService.map(functionsError(8, reason: "too-many-invites")) == .tooManyInvites)
        #expect(FirebaseTeamService.map(functionsError(7)) == .notAllowed)
        #expect(FirebaseTeamService.map(NSError(domain: NSURLErrorDomain, code: -1009)) == .network)
    }
}
