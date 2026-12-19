#if DEBUG
import Foundation

/// Servizi finti, solo nelle versioni di sviluppo: per anteprime, test unitari
/// e test dell'interfaccia. Non contattano nessun server e non esistono nell'app pubblicata.
final class FakeAuthService: AuthService {
    var currentUser: AccountUser?
    var registeredPassword = "segreta1"
    var verifiesOnReload = true
    private(set) var verificationEmailsSent = 0
    private(set) var passwordResetsSent: [String] = []
    private var onChange: (@MainActor (AccountUser?) -> Void)?

    init(user: AccountUser? = nil) {
        currentUser = user
    }

    func observeUser(_ onChange: @escaping @MainActor (AccountUser?) -> Void) {
        self.onChange = onChange
        onChange(currentUser)
    }

    func signIn(email: String, password: String) async throws(AccountError) -> AccountUser {
        guard password == registeredPassword else { throw .invalidCredentials }
        let user = AccountUser(uid: "uid-demo", email: email, displayName: "Giulia", isEmailVerified: true)
        currentUser = user
        return user
    }

    func signUp(name: String, email: String, password: String) async throws(AccountError) -> AccountUser {
        guard AccountValidation.isValidPassword(password) else { throw .weakPassword }
        let user = AccountUser(uid: "uid-new", email: email, displayName: name, isEmailVerified: false)
        currentUser = user
        verificationEmailsSent += 1
        return user
    }

    func sendVerificationEmail() async throws(AccountError) {
        verificationEmailsSent += 1
    }

    /// Token finto che passa: "apple-ok". Gli altri vengono rifiutati.
    private(set) var appleRevocations: [String] = []

    func signInWithApple(_ credential: AppleCredential) async throws(AccountError) -> AccountUser {
        guard credential.idToken == "apple-ok" else { throw .invalidCredentials }
        let user = AccountUser(uid: "uid-apple", email: "abc@privaterelay.appleid.com", displayName: "Sara", isEmailVerified: true, signsInWithApple: true)
        currentUser = user
        return user
    }

    func reauthenticate(apple credential: AppleCredential) async throws(AccountError) {
        guard currentUser?.signsInWithApple == true else { throw .wrongAppleID }
        guard credential.idToken == "apple-ok" else { throw .invalidCredentials }
    }

    func revokeApple(authorizationCode: String) async throws(AccountError) {
        appleRevocations.append(authorizationCode)
    }

    func reauthenticate(password: String) async throws(AccountError) {
        guard currentUser != nil, password == registeredPassword else { throw .invalidCredentials }
    }

    func reloadUser() async throws(AccountError) -> AccountUser? {
        guard let user = currentUser else { return nil }
        let reloaded = AccountUser(
            uid: user.uid,
            email: user.email,
            displayName: user.displayName,
            isEmailVerified: user.isEmailVerified || verifiesOnReload
        )
        currentUser = reloaded
        return reloaded
    }

    func sendPasswordReset(email: String) async throws(AccountError) {
        passwordResetsSent.append(email)
    }

    func signOut() {
        currentUser = nil
    }
}

final class FakeSalonService: SalonService {
    var salons: [String: String]
    var failure: AccountError?
    private(set) var created: [(name: String, jobRole: JobRole, workMode: WorkMode)] = []

    init(salons: [String: String] = [:]) {
        self.salons = salons
    }

    func salonID(for uid: String) async throws(AccountError) -> String? {
        if let failure { throw failure }
        return salons[uid]
    }

    func salonProfile(salonID: String, uid: String) async throws(AccountError) -> SalonProfile {
        if let failure { throw failure }
        if let last = created.last {
            return SalonProfile(name: last.name, workMode: last.workMode, jobRole: last.jobRole, isOwner: true)
        }
        return SalonProfile(name: "Salone Aurora", workMode: .solo, jobRole: .colorist, isOwner: true)
    }

    func createSalon(
        name: String,
        jobRole: JobRole,
        workMode: WorkMode,
        owner: AccountUser
    ) async throws(AccountError) -> String {
        if let failure { throw failure }
        created.append((name, jobRole, workMode))
        let salonID = "salon-\(created.count)"
        salons[owner.uid] = salonID
        return salonID
    }
}

/// Avvio dei test dell'interfaccia con una sessione finta:
/// `-HoroAIUITestSession signedOut`, `setup` oppure `ready`.
enum UITestSession {
    static var isRunning: Bool {
        ProcessInfo.processInfo.arguments.contains("-HoroAIUITestSession")
    }

    /// Schermata da aprire subito, per le foto di controllo:
    /// `-HoroAIUITestScreen clients`, `client:giulia` oppure `newClient`.
    static var screen: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-HoroAIUITestScreen"), arguments.indices.contains(index + 1) else {
            return nil
        }
        return arguments[index + 1]
    }

    static func make(arguments: [String] = ProcessInfo.processInfo.arguments) -> AppSession? {
        guard
            let index = arguments.firstIndex(of: "-HoroAIUITestSession"),
            arguments.indices.contains(index + 1)
        else { return nil }

        switch arguments[index + 1] {
        case "ready":
            let user = AccountUser(uid: "uid-demo", email: "giulia@example.com", displayName: "Giulia", isEmailVerified: true)
            let store = FakeClientStore()
            let privacy = FakePrivacyService()
            privacy.onDeleteClient = { [weak store] id in store?.removeClient(id: id) }
            let timerStore = FakeTimerStore(timers: (screen == "today" || screen?.hasPrefix("timers") == true) ? FakeTimerStore.sampleTimers : [])
            store.timerStore = timerStore
            return AppSession(
                auth: FakeAuthService(user: user),
                salons: FakeSalonService(salons: ["uid-demo": "salon-demo"]),
                clientStore: store,
                formulaStore: store,
                timerStore: timerStore,
                posaNotifier: FakePosaNotifier(),
                assistant: FakeAssistantService(),
                privacy: privacy,
                team: FakeTeamService()
            )
        case "setup":
            // Email confermata ma ancora senza salone: Configura il salone o entra con un codice.
            let user = AccountUser(uid: "uid-new", email: "marta@example.com", displayName: "Marta", isEmailVerified: true)
            let store = FakeClientStore()
            return AppSession(
                auth: FakeAuthService(user: user),
                salons: FakeSalonService(),
                clientStore: store,
                formulaStore: store,
                timerStore: FakeTimerStore(),
                posaNotifier: FakePosaNotifier(),
                assistant: FakeAssistantService(),
                privacy: FakePrivacyService(),
                team: FakeTeamService()
            )
        default:
            let store = FakeClientStore(clients: [], recipes: [])
            return AppSession(
                auth: FakeAuthService(),
                salons: FakeSalonService(),
                clientStore: store,
                formulaStore: store,
                timerStore: FakeTimerStore(),
                posaNotifier: FakePosaNotifier(),
                assistant: FakeAssistantService(),
                privacy: FakePrivacyService(),
                team: FakeTeamService()
            )
        }
    }
}

extension ClientsModel {
    /// Clienti finte per le anteprime di Xcode.
    static func preview(clients: [Client] = FakeClientStore.sampleClients) -> ClientsModel {
        let model = ClientsModel(store: FakeClientStore(clients: clients), salonID: "salon-demo", uid: "uid-demo")
        model.start()
        return model
    }
}

extension FormulasModel {
    /// Ricette finte per le anteprime di Xcode.
    static func preview(recipes: [Recipe] = FakeClientStore.sampleRecipes) -> FormulasModel {
        let model = FormulasModel(store: FakeClientStore(recipes: recipes), salonID: "salon-demo", uid: "uid-demo")
        model.start()
        return model
    }
}

extension TimersModel {
    /// Pose finte per le anteprime di Xcode.
    static func preview(timers: [PosaTimer] = FakeTimerStore.sampleTimers) -> TimersModel {
        let model = TimersModel(store: FakeTimerStore(timers: timers), notifier: FakePosaNotifier(), salonID: "salon-demo", uid: "uid-demo")
        model.start()
        return model
    }
}

extension AppSession {
    /// Sessione per le anteprime di Xcode.
    static func preview(signedIn: Bool = true) -> AppSession {
        let user = signedIn
            ? AccountUser(uid: "uid-demo", email: "giulia@example.com", displayName: "Giulia", isEmailVerified: true)
            : nil
        let store = FakeClientStore()
        let timerStore = FakeTimerStore(timers: FakeTimerStore.sampleTimers)
        store.timerStore = timerStore
        return AppSession(
            auth: FakeAuthService(user: user),
            salons: FakeSalonService(),
            clientStore: store,
            formulaStore: store,
            timerStore: timerStore,
            posaNotifier: FakePosaNotifier(),
            assistant: FakeAssistantService(),
            privacy: FakePrivacyService(),
            team: FakeTeamService()
        )
    }
}
#endif
