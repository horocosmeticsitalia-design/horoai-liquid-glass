import AuthenticationServices
import CryptoKit
import Security
import SwiftUI

/// Quello che Apple restituisce dopo Face ID, pronto per Firebase.
/// Il "nonce" lega la risposta di Apple a questa sola richiesta: nessuno può riusarla.
struct AppleCredential: Sendable {
    let idToken: String
    let rawNonce: String
    /// Serve a revocare l'accesso con Apple quando si elimina l'account.
    let authorizationCode: String?
    let fullName: PersonNameComponents?
}

enum AppleNonce {
    private static let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._")

    /// Stringa casuale presa dal generatore sicuro del sistema. Nil se il generatore non risponde.
    static func make(length: Int = 32) -> String? {
        var bytes = [UInt8](repeating: 0, count: length)
        guard SecRandomCopyBytes(kSecRandomDefault, length, &bytes) == errSecSuccess else { return nil }
        return String(bytes.map { charset[Int($0) % charset.count] })
    }

    static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

/// Il pulsante di sistema "Continua con Apple", nero e a capsula come gli altri pulsanti.
/// Se la persona chiude il foglio di Apple non succede niente.
struct AppleSignInButton: View {
    enum Purpose {
        case signIn
        case confirm
    }

    var purpose: Purpose = .signIn
    let onCredential: (AppleCredential) -> Void
    let onError: (AccountError) -> Void

    @State private var nonce: String?

    var body: some View {
        SignInWithAppleButton(purpose == .signIn ? .continue : .signIn) { request in
            let rawNonce = AppleNonce.make()
            nonce = rawNonce
            // Per confermare chi sei basta il token: niente nome ed email.
            request.requestedScopes = purpose == .signIn ? [.fullName, .email] : []
            if let rawNonce {
                request.nonce = AppleNonce.sha256(rawNonce)
            }
        } onCompletion: { result in
            handle(result)
        }
        .signInWithAppleButtonStyle(.black)
        .frame(height: HoroSize.control)
        .clipShape(.capsule)
    }

    private func handle(_ result: Result<ASAuthorization, any Error>) {
        defer { nonce = nil }
        switch result {
        case .success(let authorization):
            guard
                let apple = authorization.credential as? ASAuthorizationAppleIDCredential,
                let rawNonce = nonce,
                let tokenData = apple.identityToken,
                let idToken = String(data: tokenData, encoding: .utf8)
            else {
                Log.account.error("Risposta di Apple incompleta")
                onError(.unknown)
                return
            }
            let code = apple.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
            onCredential(AppleCredential(idToken: idToken, rawNonce: rawNonce, authorizationCode: code, fullName: apple.fullName))
        case .failure(let error):
            let nsError = error as NSError
            if nsError.domain == ASAuthorizationError.errorDomain, nsError.code == ASAuthorizationError.canceled.rawValue {
                return
            }
            Log.account.error("Accesso con Apple non riuscito \(nsError.code, privacy: .public)")
            onError(nsError.domain == NSURLErrorDomain ? .network : .unknown)
        }
    }
}
