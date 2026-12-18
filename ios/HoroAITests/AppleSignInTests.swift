import Foundation
import Testing
@testable import HoroAI

@MainActor
struct AppleSignInTests {
    private func credential(_ token: String = "apple-ok", code: String? = "code-1") -> AppleCredential {
        AppleCredential(idToken: token, rawNonce: "nonce", authorizationCode: code, fullName: nil)
    }

    @Test func nonceIsRandomAndHashedForApple() throws {
        let first = try #require(AppleNonce.make())
        let second = try #require(AppleNonce.make())
        #expect(first.count == 32)
        #expect(first != second)
        #expect(AppleNonce.sha256("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    @Test func appleSignInSkipsEmailConfirmation() async throws {
        let session = AppSession(auth: FakeAuthService(), salons: FakeSalonService())
        await session.apply(nil)
        try await session.signInWithApple(credential())
        #expect(session.user?.signsInWithApple == true)
        #expect(session.state == .settingUpSalon)
    }

    @Test func aRefusedAppleTokenKeepsYouOut() async {
        let session = AppSession(auth: FakeAuthService(), salons: FakeSalonService())
        await session.apply(nil)
        await #expect(throws: AccountError.invalidCredentials) {
            try await session.signInWithApple(credential("falso"))
        }
        #expect(session.state == .signedOut)
    }

    @Test func deletingAnAppleAccountConfirmsRevokesAndSignsOut() async throws {
        let auth = FakeAuthService()
        let privacy = FakePrivacyService()
        let session = AppSession(auth: auth, salons: FakeSalonService(), privacy: privacy)
        try await session.signInWithApple(credential())

        await #expect(throws: PrivacyError.account(.invalidCredentials)) {
            try await session.deleteAccount(apple: credential("falso"))
        }
        #expect(!privacy.accountDeleted)
        #expect(auth.appleRevocations.isEmpty)

        try await session.deleteAccount(apple: credential(code: "code-2"))
        #expect(auth.appleRevocations == ["code-2"])
        #expect(privacy.accountDeleted)
        #expect(session.state == .signedOut)
    }

    @Test func passwordAccountsCannotUseAppleToDelete() async {
        let user = AccountUser(uid: "uid-demo", email: "giulia@salone.it", displayName: "Giulia", isEmailVerified: true)
        let privacy = FakePrivacyService()
        let session = AppSession(auth: FakeAuthService(user: user), salons: FakeSalonService(), privacy: privacy)
        await session.apply(user)
        await #expect(throws: PrivacyError.notAllowed) {
            try await session.deleteAccount(apple: credential())
        }
        #expect(!privacy.accountDeleted)
    }

    @Test func firebaseErrorsForAppleBecomeClearMessages() {
        // 17012: email già usata con un altro metodo di accesso. 17024: ID Apple diverso.
        #expect(FirebaseErrorMapper.map(NSError(domain: "FIRAuthErrorDomain", code: 17012)) == .differentSignInMethod)
        #expect(FirebaseErrorMapper.map(NSError(domain: "FIRAuthErrorDomain", code: 17024)) == .wrongAppleID)
    }
}
