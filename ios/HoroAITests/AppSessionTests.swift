import Testing
@testable import HoroAI

@MainActor
struct AppSessionTests {
    private let verified = AccountUser(uid: "u1", email: "giulia@salone.it", displayName: "Giulia", isEmailVerified: true)
    private let unverified = AccountUser(uid: "u1", email: "giulia@salone.it", displayName: "Giulia", isEmailVerified: false)

    @Test func withoutServicesTheAppSaysItIsNotConfigured() {
        let session = AppSession(auth: nil, salons: nil)
        #expect(session.state == .misconfigured)
    }

    @Test func noUserShowsWelcome() async {
        let session = AppSession(auth: FakeAuthService(), salons: FakeSalonService())
        await session.apply(nil)
        #expect(session.state == .signedOut)
    }

    @Test func unverifiedEmailWaitsForConfirmation() async {
        let session = AppSession(auth: FakeAuthService(), salons: FakeSalonService())
        await session.apply(unverified)
        #expect(session.state == .verifyingEmail(email: "giulia@salone.it"))
    }

    @Test func verifiedUserWithoutSalonConfiguresIt() async {
        let session = AppSession(auth: FakeAuthService(), salons: FakeSalonService())
        await session.apply(verified)
        #expect(session.state == .settingUpSalon)
    }

    @Test func verifiedMemberEntersTheApp() async {
        let session = AppSession(auth: FakeAuthService(), salons: FakeSalonService(salons: ["u1": "s1"]))
        await session.apply(verified)
        #expect(session.state == .ready(salonID: "s1"))
    }

    @Test func salonProfileIsReadOnlyInsideASalon() async throws {
        let session = AppSession(auth: FakeAuthService(), salons: FakeSalonService(salons: ["u1": "s1"]))
        #expect(try await session.salonProfile() == nil, "Prima dell'accesso non c'è nessun salone")
        await session.apply(verified)
        let profile = try await session.salonProfile()
        #expect(profile?.name == "Salone Aurora")
        #expect(profile?.isOwner == true)
    }

    @Test func networkErrorCanBeRetried() async {
        let salons = FakeSalonService(salons: ["u1": "s1"])
        salons.failure = .network
        let session = AppSession(auth: FakeAuthService(), salons: salons)
        await session.apply(verified)
        #expect(session.state == .loadFailed(.network))

        salons.failure = nil
        await session.retry()
        #expect(session.state == .ready(salonID: "s1"))
    }

    @Test func wrongPasswordIsRejected() async {
        let session = AppSession(auth: FakeAuthService(), salons: FakeSalonService())
        await #expect(throws: AccountError.invalidCredentials) {
            try await session.signIn(email: "giulia@salone.it", password: "sbagliata1")
        }
        #expect(session.user == nil)
    }

    @Test func signUpSendsVerificationAndWaits() async throws {
        let auth = FakeAuthService()
        let session = AppSession(auth: auth, salons: FakeSalonService())
        try await session.signUp(name: " Giulia ", email: " Giulia@Salone.IT ", password: "colore12")
        #expect(session.state == .verifyingEmail(email: "giulia@salone.it"))
        #expect(auth.verificationEmailsSent == 1)
        #expect(session.user?.displayName == "Giulia")
    }

    @Test func confirmingEmailLeadsToSalonSetup() async throws {
        let auth = FakeAuthService(user: unverified)
        let session = AppSession(auth: auth, salons: FakeSalonService())
        await session.apply(unverified)

        let confirmed = try await session.checkEmailVerified()
        #expect(confirmed)
        #expect(session.state == .settingUpSalon)
    }

    @Test func unconfirmedEmailStaysOnVerification() async throws {
        let auth = FakeAuthService(user: unverified)
        auth.verifiesOnReload = false
        let session = AppSession(auth: auth, salons: FakeSalonService())
        await session.apply(unverified)

        let confirmed = try await session.checkEmailVerified()
        #expect(!confirmed)
        #expect(session.state == .verifyingEmail(email: "giulia@salone.it"))
    }

    @Test func creatingSalonEntersTheApp() async throws {
        let salons = FakeSalonService()
        let session = AppSession(auth: FakeAuthService(user: verified), salons: salons)
        await session.apply(verified)

        try await session.createSalon(name: " Salone Aurora ", jobRole: .colorist, workMode: .team)
        #expect(session.state == .ready(salonID: "salon-1"))
        #expect(salons.created.first?.name == "Salone Aurora")
        #expect(salons.created.first?.jobRole == .colorist)
    }

    @Test func unverifiedUserCannotCreateSalon() async {
        let session = AppSession(auth: FakeAuthService(user: unverified), salons: FakeSalonService())
        await session.apply(unverified)
        await #expect(throws: AccountError.permissionDenied) {
            try await session.createSalon(name: "Salone", jobRole: .owner, workMode: .solo)
        }
    }

    @Test func passwordResetUsesNormalizedEmail() async throws {
        let auth = FakeAuthService()
        let session = AppSession(auth: auth, salons: FakeSalonService())
        try await session.sendPasswordReset(email: " Giulia@Salone.IT ")
        #expect(auth.passwordResetsSent == ["giulia@salone.it"])
    }

    @Test func signOutReturnsToWelcome() async {
        let auth = FakeAuthService(user: verified)
        let session = AppSession(auth: auth, salons: FakeSalonService(salons: ["u1": "s1"]))
        await session.apply(verified)
        session.signOut()
        #expect(session.state == .signedOut)
        #expect(auth.currentUser == nil)
    }
}
