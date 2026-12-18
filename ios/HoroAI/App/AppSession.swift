import Foundation
import Observation

/// Dove si trova l'utente nel percorso di accesso. Decide quale schermata mostrare.
/// Le schermate non sono una barriera: chi vede cosa lo decidono le regole del server.
@Observable
final class AppSession {
    enum State: Equatable {
        /// Avvio o lettura del salone in corso (A01).
        case starting
        /// Il file di collegamento a Firebase manca.
        case misconfigured
        /// Nessun accesso: Benvenuto, Accedi, Crea account (A02–A05).
        case signedOut
        /// Account creato, email ancora da confermare.
        case verifyingEmail(email: String)
        /// Email confermata, salone da configurare (A06).
        case settingUpSalon
        /// Il salone non si è potuto leggere (di solito: niente rete).
        case loadFailed(AccountError)
        /// Tutto pronto: si entra nell'app.
        case ready(salonID: String)
    }

    private(set) var state: State = .starting
    private(set) var user: AccountUser?

    private let auth: (any AuthService)?
    private let salons: (any SalonService)?
    /// Schede clienti del salone aperto.
    let clientStore: (any ClientStore)?
    /// Ricette e formule del salone aperto.
    let formulaStore: (any FormulaStore)?
    /// Timer di posa del salone aperto e notifiche di fine posa.
    let timerStore: (any TimerStore)?
    let posaNotifier: any PosaNotifying
    /// Collegamento al server di Horo AI.
    let assistant: (any AssistantService)?
    /// Cancellazioni complete (clienti, account) tramite il server.
    let privacy: (any PrivacyService)?
    /// Squadra del salone: inviti e appartenenze tramite il server.
    let team: (any TeamService)?
    private var generation = 0

    init(
        auth: (any AuthService)?,
        salons: (any SalonService)?,
        clientStore: (any ClientStore)? = nil,
        formulaStore: (any FormulaStore)? = nil,
        timerStore: (any TimerStore)? = nil,
        posaNotifier: any PosaNotifying = LocalPosaNotifier(),
        assistant: (any AssistantService)? = nil,
        privacy: (any PrivacyService)? = nil,
        team: (any TeamService)? = nil
    ) {
        self.auth = auth
        self.salons = salons
        self.clientStore = clientStore
        self.formulaStore = formulaStore
        self.timerStore = timerStore
        self.posaNotifier = posaNotifier
        self.assistant = assistant
        self.privacy = privacy
        self.team = team
        if auth == nil || salons == nil {
            state = .misconfigured
        }
    }

    /// Da chiamare una volta all'avvio: segue gli accessi e le uscite.
    func start() {
        guard let auth else { return }
        auth.observeUser { [weak self] user in
            guard let self else { return }
            Task { await self.apply(user) }
        }
    }

    /// Porta la sessione nello stato giusto per questo utente.
    func apply(_ user: AccountUser?) async {
        generation += 1
        let current = generation
        self.user = user

        guard let user else {
            state = .signedOut
            return
        }
        guard user.isEmailVerified else {
            state = .verifyingEmail(email: user.email)
            return
        }
        guard let salons else {
            state = .misconfigured
            return
        }

        state = .starting
        do throws(AccountError) {
            let salonID = try await salons.salonID(for: user.uid)
            guard current == generation else { return }
            state = salonID.map { .ready(salonID: $0) } ?? .settingUpSalon
        } catch {
            guard current == generation else { return }
            state = .loadFailed(error)
        }
    }

    func retry() async {
        await apply(user)
    }

    func signIn(email: String, password: String) async throws(AccountError) {
        let auth = try requireAuth()
        let user = try await auth.signIn(
            email: AccountValidation.normalizedEmail(email),
            password: password
        )
        await apply(user)
    }

    func signUp(name: String, email: String, password: String) async throws(AccountError) {
        let auth = try requireAuth()
        let user = try await auth.signUp(
            name: AccountValidation.normalizedName(name),
            email: AccountValidation.normalizedEmail(email),
            password: password
        )
        await apply(user)
    }

    /// Accede o crea l'account con l'ID Apple: l'email arriva già confermata da Apple.
    func signInWithApple(_ credential: AppleCredential) async throws(AccountError) {
        let user = try await requireAuth().signInWithApple(credential)
        await apply(user)
    }

    /// Controlla sul server se l'email è stata confermata. Restituisce false se non ancora.
    @discardableResult
    func checkEmailVerified() async throws(AccountError) -> Bool {
        let auth = try requireAuth()
        let user = try await auth.reloadUser()
        await apply(user)
        return user?.isEmailVerified ?? false
    }

    func resendVerificationEmail() async throws(AccountError) {
        try await requireAuth().sendVerificationEmail()
    }

    func sendPasswordReset(email: String) async throws(AccountError) {
        try await requireAuth().sendPasswordReset(email: AccountValidation.normalizedEmail(email))
    }

    func createSalon(name: String, jobRole: JobRole, workMode: WorkMode) async throws(AccountError) {
        guard let salons, let user, user.isEmailVerified else { throw .permissionDenied }
        let salonID = try await salons.createSalon(
            name: AccountValidation.normalizedName(name),
            jobRole: jobRole,
            workMode: workMode,
            owner: user
        )
        generation += 1
        state = .ready(salonID: salonID)
    }

    /// Entra nel salone di un titolare con il codice di invito ricevuto.
    func joinSalon(code: String) async throws(TeamError) {
        guard let team, let user, user.isEmailVerified, state == .settingUpSalon else { throw .notAllowed }
        let salonID = try await team.acceptInvite(code: code)
        generation += 1
        state = .ready(salonID: salonID)
    }

    /// Le persone del salone aperto.
    func teamMembers() async throws(TeamError) -> [TeamMember] {
        guard case .ready(let salonID) = state, let team else { throw .notAllowed }
        return try await team.members(salonID: salonID)
    }

    /// Un codice nuovo per far entrare una persona. Il server lo permette solo al titolare.
    func createInvite(jobRole: JobRole) async throws(TeamError) -> TeamInvite {
        guard case .ready(let salonID) = state, let team else { throw .notAllowed }
        return try await team.createInvite(salonID: salonID, jobRole: jobRole)
    }

    /// Toglie una persona dalla squadra. Il server lo permette solo al titolare.
    func removeMember(uid memberUID: String) async throws(TeamError) {
        guard case .ready(let salonID) = state, let team else { throw .notAllowed }
        try await team.removeMember(salonID: salonID, memberUID: memberUID)
    }

    /// Il salone aperto, per il Profilo. Nil se non si è ancora dentro un salone.
    func salonProfile() async throws(AccountError) -> SalonProfile? {
        guard case .ready(let salonID) = state, let user, let salons else { return nil }
        return try await salons.salonProfile(salonID: salonID, uid: user.uid)
    }

    /// Elimina una cliente con storico, timer e foto. Il server lo permette solo al titolare.
    func deleteClient(id clientID: String) async throws(PrivacyError) {
        guard case .ready(let salonID) = state, let privacy else { throw .notAllowed }
        try await privacy.deleteClient(salonID: salonID, clientID: clientID)
    }

    /// Elimina l'account: prima chiede di nuovo la password, poi il server cancella tutto, poi si esce.
    func deleteAccount(password: String) async throws(PrivacyError) {
        guard let auth, let privacy, user != nil else { throw .notAllowed }
        do throws(AccountError) {
            try await auth.reauthenticate(password: password)
        } catch {
            throw .account(error)
        }
        try await privacy.deleteAccount()
        signOut()
    }

    /// Come sopra, per chi accede con Apple: si conferma con l'ID Apple,
    /// si revoca l'accesso con Apple e poi il server cancella tutto.
    func deleteAccount(apple credential: AppleCredential) async throws(PrivacyError) {
        guard let auth, let privacy, user?.signsInWithApple == true else { throw .notAllowed }
        do throws(AccountError) {
            try await auth.reauthenticate(apple: credential)
        } catch {
            throw .account(error)
        }
        if let code = credential.authorizationCode {
            do throws(AccountError) {
                try await auth.revokeApple(authorizationCode: code)
            } catch {
                // Non blocca la cancellazione: l'accesso si toglie anche da Impostazioni › ID Apple.
                Log.account.error("Revoca dell'accesso con Apple non riuscita")
            }
        }
        try await privacy.deleteAccount()
        signOut()
    }

    func signOut() {
        auth?.signOut()
        generation += 1
        user = nil
        state = .signedOut
    }

    private func requireAuth() throws(AccountError) -> any AuthService {
        guard let auth else { throw .notConfigured }
        return auth
    }
}
