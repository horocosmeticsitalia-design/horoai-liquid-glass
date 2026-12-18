import Foundation
import LocalAuthentication
import Observation
import os

extension Log {
    nonisolated static let security = Logger(subsystem: "com.horocosmetics.horoai", category: "security")
}

/// Come si sblocca l'iPhone: decide il testo del pulsante.
enum DeviceUnlockKind: Equatable, Sendable {
    case faceID
    case touchID
    case opticID
    case passcode

    var buttonTitle: String {
        switch self {
        case .faceID: String(localized: "Sblocca con Face ID")
        case .touchID: String(localized: "Sblocca con Touch ID")
        case .opticID: String(localized: "Sblocca con Optic ID")
        case .passcode: String(localized: "Sblocca con il codice")
        }
    }

    var name: String {
        switch self {
        case .faceID: String(localized: "Face ID")
        case .touchID: String(localized: "Touch ID")
        case .opticID: String(localized: "Optic ID")
        case .passcode: String(localized: "Codice dell'iPhone")
        }
    }
}

enum DeviceUnlockResult: Equatable, Sendable {
    case unlocked
    case cancelled
    /// Sull'iPhone non c'è un codice: non si può proteggere l'app.
    case unavailable
}

/// Chiede all'iPhone di riconoscere il proprietario.
protocol DeviceAuthenticator: AnyObject {
    func unlockKind() -> DeviceUnlockKind
    func authenticate(reason: String) async -> DeviceUnlockResult
}

/// Face ID, Touch ID o, se non vanno, il codice dell'iPhone.
final class LocalDeviceAuthenticator: DeviceAuthenticator {
    func unlockKind() -> DeviceUnlockKind {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else { return .passcode }
        switch context.biometryType {
        case .faceID: return .faceID
        case .touchID: return .touchID
        case .opticID: return .opticID
        default: return .passcode
        }
    }

    func authenticate(reason: String) async -> DeviceUnlockResult {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            Log.security.error("Sblocco non disponibile: \(error?.code ?? 0, privacy: .public)")
            return .unavailable
        }
        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, error in
                if let error {
                    Log.security.info("Sblocco non riuscito: \((error as NSError).code, privacy: .public)")
                }
                continuation.resume(returning: success ? .unlocked : .cancelled)
            }
        }
    }
}

/// Blocco dell'app: all'apertura e dopo un minuto in background serve Face ID (o il codice).
/// Protegge le schede delle clienti se l'iPhone resta sbloccato in mano ad altri.
@Observable
final class AppLock {
    /// Quanto può restare l'app in background senza chiedere di nuovo lo sblocco.
    static let gracePeriod: TimeInterval = 60

    private(set) var isLocked: Bool
    private(set) var isAuthenticating = false
    private(set) var message: String?
    /// Cresce a ogni nuovo blocco: la schermata di blocco lo usa per chiedere lo sblocco una volta sola.
    private(set) var lockCount = 0
    let kind: DeviceUnlockKind

    @ObservationIgnored private let authenticator: any DeviceAuthenticator
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var backgroundedAt: Date?

    init(authenticator: any DeviceAuthenticator, startsLocked: Bool = true, now: @escaping () -> Date = { .now }) {
        self.authenticator = authenticator
        self.now = now
        self.isLocked = startsLocked
        self.kind = authenticator.unlockKind()
    }

    var summary: String {
        String(localized: "\(kind.name) dopo 1 minuto")
    }

    func didEnterBackground() {
        guard !isLocked else { return }
        backgroundedAt = now()
    }

    func didBecomeActive() {
        defer { backgroundedAt = nil }
        guard let backgroundedAt, now().timeIntervalSince(backgroundedAt) >= Self.gracePeriod else { return }
        lock()
    }

    func lock() {
        guard !isLocked else { return }
        isLocked = true
        message = nil
        lockCount += 1
    }

    /// Chi ha appena scritto email e password non deve anche sbloccare.
    func unlockAfterSignIn() {
        isLocked = false
        message = nil
        backgroundedAt = nil
    }

    func unlock() async {
        guard isLocked, !isAuthenticating else { return }
        isAuthenticating = true
        defer { isAuthenticating = false }
        switch await authenticator.authenticate(reason: String(localized: "Sblocca Horo AI per vedere le schede delle tue clienti.")) {
        case .unlocked:
            isLocked = false
            message = nil
        case .cancelled:
            message = nil
        case .unavailable:
            message = String(localized: "Imposta un codice sull'iPhone (Impostazioni › Face ID e codice) per proteggere le schede delle clienti.")
        }
    }
}

#if DEBUG
/// Sblocco finto per anteprime e test: la prima richiesta automatica si annulla, le altre riescono.
final class FakeDeviceAuthenticator: DeviceAuthenticator {
    private(set) var attempts = 0
    var results: [DeviceUnlockResult]

    init(results: [DeviceUnlockResult] = [.unlocked]) {
        self.results = results
    }

    func unlockKind() -> DeviceUnlockKind { .faceID }

    func authenticate(reason: String) async -> DeviceUnlockResult {
        defer { attempts += 1 }
        return results.indices.contains(attempts) ? results[attempts] : (results.last ?? .unlocked)
    }
}
#endif
