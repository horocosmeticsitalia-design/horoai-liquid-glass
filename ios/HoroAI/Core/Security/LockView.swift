import SwiftUI

/// Schermata di blocco: copre tutto finché non sblocchi con Face ID o con il codice.
struct LockView: View {
    @Environment(AppLock.self) private var lock
    @Environment(AppSession.self) private var session

    var body: some View {
        VStack(spacing: HoroSpacing.section) {
            Spacer()
            BrandMark(size: 96)
            VStack(spacing: HoroSpacing.s) {
                Text("Horo AI è bloccato")
                    .font(HoroFont.pageTitle)
                    .tracking(HoroFont.Tracking.pageTitle)
                    .foregroundStyle(HoroColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Sblocca per vedere le schede delle tue clienti.")
                    .font(HoroFont.body)
                    .foregroundStyle(HoroColor.ink2)
                    .multilineTextAlignment(.center)
            }
            if let message = lock.message {
                FormMessage(text: message)
            }
            Spacer()
            Button {
                Task { await lock.unlock() }
            } label: {
                BusyLabel(title: lock.kind.buttonTitle, isBusy: lock.isAuthenticating)
            }
            .buttonStyle(.horoGold)
            .disabled(lock.isAuthenticating)
            Button("Esci dall'account") { session.signOut() }
                .buttonStyle(.horoLink)
        }
        .padding(.horizontal, HoroSpacing.screen)
        .padding(.bottom, HoroSpacing.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { HaloBackground() }
        .task(id: lock.lockCount) {
            // Chiede subito lo sblocco, una volta per ogni blocco: poi c'è il pulsante.
            await lock.unlock()
        }
    }
}

/// Mostra il blocco sopra l'app quando serve e lo aggiorna con il ciclo di vita.
private struct AppLockModifier: ViewModifier {
    let lock: AppLock
    let session: AppSession
    @Environment(\.scenePhase) private var scenePhase

    /// Il blocco vale solo quando ci sono dati da proteggere.
    private var protectsContent: Bool {
        switch session.state {
        case .starting, .misconfigured, .signedOut: false
        case .verifyingEmail, .settingUpSalon, .loadFailed, .ready: true
        }
    }

    func body(content: Content) -> some View {
        content
            // Con l'app bloccata nemmeno VoiceOver legge quello che c'è sotto.
            .accessibilityHidden(lock.isLocked && protectsContent)
            .overlay {
                if lock.isLocked && protectsContent {
                    // Il blocco sta sopra a tutto: riceve qui sessione e blocco.
                    LockView()
                        .environment(session)
                        .environment(lock)
                        .transition(.opacity)
                }
            }
            .environment(lock)
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .background: lock.didEnterBackground()
                case .active: lock.didBecomeActive()
                default: break
                }
            }
            .onChange(of: session.state) { old, _ in
                if old == .signedOut {
                    lock.unlockAfterSignIn()
                }
            }
    }
}

extension View {
    func appLock(_ lock: AppLock, session: AppSession) -> some View {
        modifier(AppLockModifier(lock: lock, session: session))
    }
}
