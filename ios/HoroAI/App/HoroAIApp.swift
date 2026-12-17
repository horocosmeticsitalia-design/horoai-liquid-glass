import SwiftUI

@main
struct HoroAIApp: App {
    @State private var session: AppSession

    init() {
        HoroFont.registerBundledFonts()
        HoroFont.applyNavigationBarStyle()
        _session = State(initialValue: Self.makeSession())
    }

    var body: some Scene {
        WindowGroup {
            SessionRootView()
                .environment(session)
                .privacyShield()
                .task { session.start() }
        }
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
            formulaStore: FirestoreFormulaStore()
        )
    }
}
