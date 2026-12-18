import FirebaseFunctions
import Foundation

/// Errori della cancellazione dei dati, con il testo da mostrare.
enum PrivacyError: Error, Equatable {
    case network
    case notAllowed
    case recentLoginRequired
    case salonHasMembers
    case account(AccountError)
    case unknown

    var message: String {
        switch self {
        case .network:
            String(localized: "Nessuna connessione. Riprova quando sei online.")
        case .notAllowed:
            String(localized: "Solo il titolare del salone può eliminare le schede delle clienti.")
        case .recentLoginRequired:
            String(localized: "Per sicurezza inserisci di nuovo la password e riprova.")
        case .salonHasMembers:
            String(localized: "Nel tuo salone lavorano altre persone: prima passa il salone a un'altra titolare o togli i collaboratori.")
        case .account(let error):
            error.message
        case .unknown:
            String(localized: "Qualcosa non ha funzionato. Non è stato cancellato nulla: riprova tra poco.")
        }
    }
}

/// Diritto all'oblio: le cancellazioni complete passano dalle funzioni server in Europa.
protocol PrivacyService: AnyObject {
    /// Elimina scheda, storico, timer e foto della cliente.
    func deleteClient(salonID: String, clientID: String) async throws(PrivacyError)
    /// Elimina l'account e i saloni di cui si è l'unica persona. Serve un accesso recente.
    func deleteAccount() async throws(PrivacyError)
}

final class FirebasePrivacyService: PrivacyService {
    private nonisolated struct ClientRequest: Encodable, Sendable {
        let salonId: String
        let clientId: String
    }

    private nonisolated struct EmptyRequest: Encodable, Sendable {}

    private nonisolated struct DeletionResult: Decodable, Sendable {
        let deleted: Bool
    }

    private let deleteClientCall: Callable<ClientRequest, DeletionResult>
    private let deleteAccountCall: Callable<EmptyRequest, DeletionResult>

    init() {
        let functions = Functions.functions(region: "europe-west1")
        var deleteClientCall = functions.httpsCallable("deleteClient", requestAs: ClientRequest.self, responseAs: DeletionResult.self)
        deleteClientCall.timeoutInterval = 120
        var deleteAccountCall = functions.httpsCallable("deleteAccount", requestAs: EmptyRequest.self, responseAs: DeletionResult.self)
        deleteAccountCall.timeoutInterval = 300
        self.deleteClientCall = deleteClientCall
        self.deleteAccountCall = deleteAccountCall
    }

    func deleteClient(salonID: String, clientID: String) async throws(PrivacyError) {
        do {
            _ = try await deleteClientCall.call(ClientRequest(salonId: salonID, clientId: clientID))
        } catch {
            throw Self.map(error)
        }
    }

    func deleteAccount() async throws(PrivacyError) {
        do {
            _ = try await deleteAccountCall.call(EmptyRequest())
        } catch {
            throw Self.map(error)
        }
    }

    /// Nei log solo dominio e codice.
    nonisolated static func map(_ error: any Error) -> PrivacyError {
        let nsError = error as NSError
        Log.security.error("Errore cancellazione \(nsError.domain, privacy: .public) \(nsError.code, privacy: .public)")
        if nsError.domain == NSURLErrorDomain { return .network }
        guard nsError.domain == FunctionsErrorDomain, let code = FunctionsErrorCode(rawValue: nsError.code) else {
            return .unknown
        }
        let reason = (nsError.userInfo[FunctionsErrorDetailsKey] as? [String: Any])?["reason"] as? String
        switch code {
        case .unauthenticated, .permissionDenied: return .notAllowed
        case .failedPrecondition:
            switch reason {
            case "recent-login": return .recentLoginRequired
            case "salon-has-members": return .salonHasMembers
            default: return .unknown
            }
        case .unavailable, .deadlineExceeded: return .network
        default: return .unknown
        }
    }
}

#if DEBUG
/// Cancellazioni finte per anteprime e test.
final class FakePrivacyService: PrivacyService {
    private(set) var deletedClients: [String] = []
    private(set) var accountDeleted = false
    var failure: PrivacyError?
    /// Chiamata quando una cliente viene "eliminata", per toglierla anche dai dati finti.
    var onDeleteClient: ((String) -> Void)?

    func deleteClient(salonID: String, clientID: String) async throws(PrivacyError) {
        if let failure { throw failure }
        deletedClients.append(clientID)
        onDeleteClient?(clientID)
    }

    func deleteAccount() async throws(PrivacyError) {
        if let failure { throw failure }
        accountDeleted = true
    }
}
#endif
