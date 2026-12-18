import SwiftUI
import UserNotifications

@main
struct HoroAIApp: App {
    @State private var session: AppSession
    @State private var lock: AppLock
    /// Tenuto qui per tutta la vita dell'app: iOS lo ricorda solo in modo debole.
    private let notificationPresenter = PosaNotificationPresenter()

    init() {
        HoroFont.registerBundledFonts()
        HoroFont.applyNavigationBarStyle()
        UNUserNotificationCenter.current().delegate = notificationPresenter
        _session = State(initialValue: Self.makeSession())
        _lock = State(initialValue: Self.makeLock())
    }

    var body: some Scene {
        WindowGroup {
            SessionRootView()
                .environment(session)
                .securityCover(lock: lock, session: session)
                .task { session.start() }
        }
    }

    private static func makeLock() -> AppLock {
        #if DEBUG
        if UITestSession.isRunning {
            // Nei test l'app parte sbloccata, salvo `-HoroAIUITestLock locked`:
            // la prima richiesta automatica viene annullata, il pulsante sblocca.
            let locked = ProcessInfo.processInfo.arguments.contains("-HoroAIUITestLock")
            return AppLock(authenticator: FakeDeviceAuthenticator(results: [.cancelled, .unlocked]), startsLocked: locked)
        }
        #endif
        return AppLock(authenticator: LocalDeviceAuthenticator())
    }

    private static func makeSession() -> AppSession {
        #if DEBUG
        if let testSession = UITestSession.make() {
            return testSession
        }
        #endif
        guard FirebaseSetup.configure() else {
            return AppSession(auth: nil, salons: nil)
        }
        return AppSession(
            auth: FirebaseAuthService(),
            salons: FirestoreSalonService(),
            clientStore: FirestoreClientStore(),
            formulaStore: FirestoreFormulaStore(),
            timerStore: FirestoreTimerStore(),
            assistant: FirebaseAssistantService(),
            privacy: FirebasePrivacyService(),
            team: FirebaseTeamService()
        )
    }
}
