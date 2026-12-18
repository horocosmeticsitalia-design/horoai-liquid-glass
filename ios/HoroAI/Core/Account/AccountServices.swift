import Foundation

/// Accesso dell'utente. L'implementazione vera usa Firebase Authentication;
/// nei test e nelle anteprime se ne usa una finta.
protocol AuthService: AnyObject {
    var currentUser: AccountUser? { get }

    /// Avvisa quando l'utente entra o esce (anche se il server chiude la sessione).
    func observeUser(_ onChange: @escaping @MainActor (AccountUser?) -> Void)

    func signIn(email: String, password: String) async throws(AccountError) -> AccountUser
    func signUp(name: String, email: String, password: String) async throws(AccountError) -> AccountUser
    /// Accede o crea l'account con l'ID Apple.
    func signInWithApple(_ credential: AppleCredential) async throws(AccountError) -> AccountUser
    func sendVerificationEmail() async throws(AccountError)
    /// Ricarica l'utente dal server e rinnova il token,
    /// così le regole del database vedono l'email confermata.
    func reloadUser() async throws(AccountError) -> AccountUser?
    func sendPasswordReset(email: String) async throws(AccountError)
    /// Chiede di nuovo la password: serve prima delle operazioni che non si possono annullare.
    func reauthenticate(password: String) async throws(AccountError)
    /// Come sopra, per chi accede con Apple.
    func reauthenticate(apple credential: AppleCredential) async throws(AccountError)
    /// Toglie a Horo AI l'accesso con questo ID Apple (richiesto da Apple quando si elimina l'account).
    func revokeApple(authorizationCode: String) async throws(AccountError)
    func signOut()
}

/// Saloni e appartenenze. Ogni lettura e scrittura passa dalle regole del database.
protocol SalonService: AnyObject {
    /// Il salone di cui l'utente è membro, se esiste.
    func salonID(for uid: String) async throws(AccountError) -> String?

    /// Nome e modo di lavorare del salone, e il tuo ruolo. Solo lettura.
    func salonProfile(salonID: String, uid: String) async throws(AccountError) -> SalonProfile

    func createSalon(
        name: String,
        jobRole: JobRole,
        workMode: WorkMode,
        owner: AccountUser
    ) async throws(AccountError) -> String
}
