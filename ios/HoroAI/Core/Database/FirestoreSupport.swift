import FirebaseFirestore
import Foundation
import os

/// Traduce gli errori di Firestore in errori dell'app. Registra solo dominio e codice.
enum FirestoreErrors {
    nonisolated static func map(_ error: any Error) -> DataError {
        let nsError = error as NSError
        Log.data.error("Errore \(nsError.domain, privacy: .public) \(nsError.code, privacy: .public)")
        guard nsError.domain == FirestoreErrorDomain, let code = FirestoreErrorCode.Code(rawValue: nsError.code) else {
            return .unknown
        }
        switch code {
        case .permissionDenied, .unauthenticated: return .permissionDenied
        case .unavailable, .deadlineExceeded: return .network
        case .invalidArgument, .failedPrecondition: return .invalidData
        default: return .unknown
        }
    }
}

/// Ascolto di Firestore che si ferma da solo quando nessuno lo tiene più.
final class FirestoreListenerToken: ListenerToken {
    private var registration: (any ListenerRegistration)?

    init(_ registration: any ListenerRegistration) {
        self.registration = registration
    }

    func cancel() {
        registration?.remove()
        registration = nil
    }

    isolated deinit {
        registration?.remove()
    }
}
