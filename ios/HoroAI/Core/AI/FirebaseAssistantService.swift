import FirebaseFunctions
import Foundation

/// Chiama la funzione `askHoroAI` in Europa (Belgio). Il token di accesso lo aggiunge Firebase.
final class FirebaseAssistantService: AssistantService {
    private let callable: Callable<AssistantRequest, AssistantReply>

    init() {
        var callable = Functions.functions(region: "europe-west1")
            .httpsCallable("askHoroAI", requestAs: AssistantRequest.self, responseAs: AssistantReply.self)
        callable.timeoutInterval = 70
        self.callable = callable
    }

    func ask(_ request: AssistantRequest) async throws(AssistantError) -> AssistantReply {
        do {
            return try await callable.call(request)
        } catch {
            throw Self.map(error)
        }
    }

    /// Nei log solo dominio e codice, mai la domanda o la risposta.
    nonisolated static func map(_ error: any Error) -> AssistantError {
        let nsError = error as NSError
        Log.ai.error("Errore \(nsError.domain, privacy: .public) \(nsError.code, privacy: .public)")
        if nsError.domain == NSURLErrorDomain { return .network }
        guard nsError.domain == FunctionsErrorDomain, let code = FunctionsErrorCode(rawValue: nsError.code) else {
            return .unknown
        }
        let reason = (nsError.userInfo[FunctionsErrorDetailsKey] as? [String: Any])?["reason"] as? String
        switch code {
        case .unauthenticated, .permissionDenied: return .notAllowed
        case .invalidArgument: return reason == "personal-data" ? .personalData : .invalidQuestion
        case .resourceExhausted: return .dailyLimit
        case .failedPrecondition: return .refused
        case .unavailable, .deadlineExceeded: return .unavailable
        default: return .unknown
        }
    }
}
