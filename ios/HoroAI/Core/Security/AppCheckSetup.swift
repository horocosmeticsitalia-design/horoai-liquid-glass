import FirebaseAppCheck
import FirebaseCore

/// Sceglie come l'app dimostra a Firebase di essere l'app vera, scaricata
/// dall'App Store e non modificata.
/// - Sul telefono: App Attest di Apple, la chiave resta nel chip di sicurezza.
/// - Nel simulatore, solo nelle versioni di sviluppo: il fornitore di prova di
///   Firebase. Il suo codice di prova si registra a mano in console e non va
///   mai scritto nel repository.
nonisolated final class HoroAppCheckProviderFactory: NSObject, AppCheckProviderFactory {
    func createProvider(with app: FirebaseApp) -> (any AppCheckProvider)? {
        #if DEBUG && targetEnvironment(simulator)
        return AppCheckDebugProvider(app: app)
        #else
        return AppAttestProvider(app: app)
        #endif
    }
}

enum AppCheckSetup {
    /// Va chiamato prima di `FirebaseApp.configure`.
    static func install() {
        AppCheck.setAppCheckProviderFactory(HoroAppCheckProviderFactory())
    }
}
