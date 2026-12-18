import Foundation

/// L'utente che ha fatto l'accesso, come lo vede l'app.
/// Contiene solo ciò che serve alle schermate: niente token.
struct AccountUser: Equatable, Sendable {
    let uid: String
    let email: String
    let displayName: String
    let isEmailVerified: Bool
    /// Accede con Apple: niente password, si conferma con l'ID Apple.
    var signsInWithApple = false
}

/// Il ruolo di lavoro scelto in configurazione.
/// I permessi veri (titolare del salone o no) li decide il server, non questo valore.
enum JobRole: String, CaseIterable, Sendable {
    case owner = "titolare"
    case colorist = "colorista"
    case collaborator = "collaboratore"

    var title: LocalizedStringResource {
        switch self {
        case .owner: "Titolare"
        case .colorist: "Colorista"
        case .collaborator: "Collaboratore"
        }
    }
}

/// Come lavora il salone: da soli o con una squadra.
enum WorkMode: String, CaseIterable, Sendable {
    case solo
    case team
}

/// Il salone aperto e il tuo posto lì, per il Profilo.
struct SalonProfile: Equatable, Sendable {
    let name: String
    let workMode: WorkMode
    let jobRole: JobRole
    /// Titolare per il server (non il ruolo di lavoro scelto).
    let isOwner: Bool
}

/// Errori di accesso tradotti in messaggi per chi usa l'app.
/// I messaggi non rivelano mai se un'email è registrata.
enum AccountError: Error, Equatable {
    case invalidCredentials
    case emailAlreadyInUse
    case weakPassword
    case invalidEmail
    case network
    case tooManyRequests
    case permissionDenied
    case notConfigured
    /// L'email ha già un account con password: non si crea un secondo account.
    case differentSignInMethod
    /// Per confermare serve lo stesso ID Apple dell'account.
    case wrongAppleID
    case unknown

    var message: String {
        switch self {
        case .invalidCredentials:
            String(localized: "Email o password non corretti.")
        case .emailAlreadyInUse:
            String(localized: "Con questa email c'è già un account. Prova ad accedere.")
        case .weakPassword:
            String(localized: "La password deve avere almeno 8 caratteri, con almeno una lettera minuscola e un numero.")
        case .invalidEmail:
            String(localized: "Controlla l'indirizzo email.")
        case .network:
            String(localized: "Nessuna connessione. Riprova quando sei online.")
        case .tooManyRequests:
            String(localized: "Troppi tentativi. Aspetta qualche minuto e riprova.")
        case .permissionDenied:
            String(localized: "Non hai il permesso per questa operazione.")
        case .notConfigured:
            String(localized: "L'app non è collegata al server. Avvisa chi la sviluppa.")
        case .differentSignInMethod:
            String(localized: "Con questa email hai già un account con password. Accedi con email e password.")
        case .wrongAppleID:
            String(localized: "Usa lo stesso ID Apple con cui accedi a Horo AI.")
        case .unknown:
            String(localized: "Qualcosa non ha funzionato. Riprova.")
        }
    }
}
