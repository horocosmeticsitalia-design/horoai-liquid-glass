@preconcurrency import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import Foundation
import os

/// Collega l'app al progetto Firebase usando il file GoogleService-Info.plist.
/// Il file si scarica dalla console e non sta nel repository: senza file l'app
/// mostra un avviso invece di chiudersi.
enum FirebaseSetup {
    static func configure(bundle: Bundle = .main) -> Bool {
        if FirebaseApp.app() != nil { return true }
        guard
            let path = bundle.path(forResource: "GoogleService-Info", ofType: "plist"),
            let options = FirebaseOptions(contentsOfFile: path)
        else {
            Log.account.error("File di configurazione Firebase mancante")
            return false
        }
        AppCheckSetup.install()
        FirebaseApp.configure(options: options)
        Auth.auth().languageCode = "it"
        return true
    }
}

enum Log {
    nonisolated static let account = Logger(subsystem: "com.horocosmetics.horoai", category: "account")
}

/// Traduce gli errori di Firebase in errori dell'app. Nei log finisce solo il codice numerico.
enum FirebaseErrorMapper {
    static func map(_ error: any Error) -> AccountError {
        let nsError = error as NSError
        Log.account.error("Errore \(nsError.domain, privacy: .public) \(nsError.code, privacy: .public)")

        if nsError.domain == AuthErrors.domain, let code = AuthErrorCode(rawValue: nsError.code) {
            switch code {
            case .wrongPassword, .userNotFound, .invalidCredential, .userDisabled:
                return .invalidCredentials
            case .emailAlreadyInUse:
                return .emailAlreadyInUse
            case .weakPassword, .passwordDoesNotMeetRequirements:
                return .weakPassword
            case .invalidEmail, .invalidRecipientEmail:
                return .invalidEmail
            case .accountExistsWithDifferentCredential, .credentialAlreadyInUse:
                return .differentSignInMethod
            case .userMismatch:
                return .wrongAppleID
            case .networkError:
                return .network
            case .tooManyRequests:
                return .tooManyRequests
            default:
                return .unknown
            }
        }
        if nsError.domain == FirestoreErrorDomain, let code = FirestoreErrorCode.Code(rawValue: nsError.code) {
            switch code {
            case .permissionDenied, .unauthenticated:
                return .permissionDenied
            case .unavailable, .deadlineExceeded:
                return .network
            default:
                return .unknown
            }
        }
        if nsError.domain == NSURLErrorDomain {
            return .network
        }
        return .unknown
    }
}

final class FirebaseAuthService: AuthService {
    private let auth: Auth
    private var listener: (any NSObjectProtocol)?

    init(auth: Auth = .auth()) {
        self.auth = auth
    }

    var currentUser: AccountUser? {
        auth.currentUser.map(Self.account)
    }

    func observeUser(_ onChange: @escaping @MainActor (AccountUser?) -> Void) {
        if let listener {
            auth.removeStateDidChangeListener(listener)
        }
        listener = auth.addStateDidChangeListener { _, user in
            let account = user.map(Self.account)
            Task { @MainActor in onChange(account) }
        }
    }

    func signIn(email: String, password: String) async throws(AccountError) -> AccountUser {
        do {
            let result = try await auth.signIn(withEmail: email, password: password)
            return Self.account(result.user)
        } catch {
            throw FirebaseErrorMapper.map(error)
        }
    }

    func signUp(name: String, email: String, password: String) async throws(AccountError) -> AccountUser {
        let user: User
        do {
            user = try await auth.createUser(withEmail: email, password: password).user
        } catch {
            throw FirebaseErrorMapper.map(error)
        }
        // L'account esiste già: se nome o email di conferma non partono, si riprova dopo.
        do {
            let change = user.createProfileChangeRequest()
            change.displayName = name
            try await change.commitChanges()
        } catch {
            Log.account.error("Nome del profilo non salvato")
        }
        do {
            try await user.sendEmailVerification()
        } catch {
            Log.account.error("Email di conferma non inviata")
        }
        return Self.account(user)
    }

    func signInWithApple(_ apple: AppleCredential) async throws(AccountError) -> AccountUser {
        let credential = OAuthProvider.appleCredential(
            withIDToken: apple.idToken,
            rawNonce: apple.rawNonce,
            fullName: apple.fullName
        )
        let user: User
        do {
            user = try await auth.signIn(with: credential).user
        } catch {
            throw FirebaseErrorMapper.map(error)
        }
        // Apple dà il nome solo al primo accesso: si salva nel profilo.
        let name = apple.fullName.map { PersonNameComponentsFormatter.localizedString(from: $0, style: .default) } ?? ""
        if (user.displayName ?? "").isEmpty, !name.isEmpty {
            do {
                let change = user.createProfileChangeRequest()
                change.displayName = String(name.prefix(AccountValidation.nameMaxLength))
                try await change.commitChanges()
            } catch {
                Log.account.error("Nome del profilo non salvato")
            }
        }
        return Self.account(auth.currentUser ?? user)
    }

    func reauthenticate(apple: AppleCredential) async throws(AccountError) {
        guard let user = auth.currentUser else { throw .invalidCredentials }
        let credential = OAuthProvider.appleCredential(withIDToken: apple.idToken, rawNonce: apple.rawNonce, fullName: nil)
        do {
            try await user.reauthenticate(with: credential)
            _ = try await user.getIDTokenResult(forcingRefresh: true)
        } catch {
            throw FirebaseErrorMapper.map(error)
        }
    }

    func revokeApple(authorizationCode: String) async throws(AccountError) {
        do {
            try await auth.revokeToken(withAuthorizationCode: authorizationCode)
        } catch {
            throw FirebaseErrorMapper.map(error)
        }
    }

    func sendVerificationEmail() async throws(AccountError) {
        guard let user = auth.currentUser else { throw .invalidCredentials }
        do {
            try await user.sendEmailVerification()
        } catch {
            throw FirebaseErrorMapper.map(error)
        }
    }

    func reloadUser() async throws(AccountError) -> AccountUser? {
        guard let user = auth.currentUser else { return nil }
        do {
            try await user.reload()
            if user.isEmailVerified {
                _ = try await user.getIDTokenResult(forcingRefresh: true)
            }
            return auth.currentUser.map(Self.account)
        } catch {
            throw FirebaseErrorMapper.map(error)
        }
    }

    func reauthenticate(password: String) async throws(AccountError) {
        guard let user = auth.currentUser, let email = user.email else { throw .invalidCredentials }
        do {
            let credential = EmailAuthProvider.credential(withEmail: email, password: password)
            try await user.reauthenticate(with: credential)
            // Token nuovo: il server vede che l'accesso è appena avvenuto.
            _ = try await user.getIDTokenResult(forcingRefresh: true)
        } catch {
            throw FirebaseErrorMapper.map(error)
        }
    }

    func sendPasswordReset(email: String) async throws(AccountError) {
        do {
            try await auth.sendPasswordReset(withEmail: email)
        } catch {
            let mapped = FirebaseErrorMapper.map(error)
            // Stesso esito per indirizzi registrati e non: non si rivela chi ha un account.
            if mapped == .invalidCredentials { return }
            throw mapped
        }
    }

    func signOut() {
        do {
            try auth.signOut()
        } catch {
            Log.account.error("Uscita non riuscita")
        }
    }

    private static func account(_ user: User) -> AccountUser {
        AccountUser(
            uid: user.uid,
            email: user.email ?? "",
            displayName: user.displayName ?? "",
            isEmailVerified: user.isEmailVerified,
            signsInWithApple: user.providerData.contains { $0.providerID == "apple.com" }
        )
    }
}

final class FirestoreSalonService: SalonService {
    private let db: Firestore

    init(db: Firestore = .firestore()) {
        self.db = db
    }

    func salonID(for uid: String) async throws(AccountError) -> String? {
        let salonID: String
        do {
            let profile = try await db.collection("users").document(uid).getDocument()
            guard let value = profile.get("salonId") as? String, !value.isEmpty else { return nil }
            salonID = value
        } catch {
            throw FirebaseErrorMapper.map(error)
        }
        do {
            let membership = try await db.collection("salons").document(salonID)
                .collection("members").document(uid).getDocument()
            return membership.exists ? salonID : nil
        } catch {
            let mapped = FirebaseErrorMapper.map(error)
            // Non più membro di quel salone: si riparte dalla configurazione.
            if mapped == .permissionDenied { return nil }
            throw mapped
        }
    }

    func salonProfile(salonID: String, uid: String) async throws(AccountError) -> SalonProfile {
        do {
            let salon = db.collection("salons").document(salonID)
            let salonData = try await salon.getDocument()
            let memberData = try await salon.collection("members").document(uid).getDocument()
            guard
                let name = salonData.get("name") as? String,
                let workMode = (salonData.get("workMode") as? String).flatMap(WorkMode.init(rawValue:)),
                let jobRole = (memberData.get("jobRole") as? String).flatMap(JobRole.init(rawValue:))
            else { throw AccountError.unknown }
            return SalonProfile(name: name, workMode: workMode, jobRole: jobRole, isOwner: memberData.get("role") as? String == "owner")
        } catch let error as AccountError {
            throw error
        } catch {
            throw FirebaseErrorMapper.map(error)
        }
    }

    func createSalon(
        name: String,
        jobRole: JobRole,
        workMode: WorkMode,
        owner: AccountUser
    ) async throws(AccountError) -> String {
        let salon = db.collection("salons").document()
        let member = salon.collection("members").document(owner.uid)
        let profile = db.collection("users").document(owner.uid)

        // Salone, appartenenza da titolare e profilo si scrivono insieme:
        // le regole del database accettano il salone solo così.
        let batch = db.batch()
        batch.setData([
            "name": name,
            "ownerUid": owner.uid,
            "workMode": workMode.rawValue,
            "createdAt": FieldValue.serverTimestamp(),
        ], forDocument: salon)
        batch.setData([
            "role": "owner",
            "jobRole": jobRole.rawValue,
            "joinedAt": FieldValue.serverTimestamp(),
        ], forDocument: member)
        batch.setData([
            "displayName": Self.profileName(for: owner),
            "salonId": salon.documentID,
            "updatedAt": FieldValue.serverTimestamp(),
        ], forDocument: profile)

        do {
            try await batch.commit()
        } catch {
            throw FirebaseErrorMapper.map(error)
        }
        return salon.documentID
    }

    private static func profileName(for user: AccountUser) -> String {
        let name = AccountValidation.normalizedName(user.displayName)
        if AccountValidation.isValidName(name) { return name }
        let fallback = user.email.split(separator: "@").first.map(String.init) ?? ""
        return String(fallback.prefix(AccountValidation.nameMaxLength)).isEmpty
            ? "Utente"
            : String(fallback.prefix(AccountValidation.nameMaxLength))
    }
}
