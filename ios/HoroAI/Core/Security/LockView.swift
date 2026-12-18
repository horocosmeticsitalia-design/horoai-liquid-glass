import SwiftUI
import UIKit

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

/// Finestra sopra a tutto: copre anche fogli e schermate a tutto schermo,
/// e nasconde a VoiceOver quello che c'è sotto.
final class CoverWindow {
    enum Mode: Equatable {
        case lock
        case privacy
    }

    private var window: UIWindow?
    private var mode: Mode?

    func show(_ mode: Mode, lock: AppLock, session: AppSession) {
        guard self.mode != mode || window == nil else { return }
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState != .unattached }) else { return }
        let window = self.window ?? UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        let root: AnyView = switch mode {
        case .lock: AnyView(LockView().environment(session).environment(lock))
        case .privacy: AnyView(PrivacyCover())
        }
        let host = UIHostingController(rootView: root)
        host.view.backgroundColor = UIColor(HoroColor.page)
        window.rootViewController = host
        window.isHidden = false
        self.window = window
        self.mode = mode
        setContentHidden(true, in: scene)
    }

    func hide() {
        guard let window else { return }
        if let scene = window.windowScene {
            setContentHidden(false, in: scene)
        }
        window.isHidden = true
        window.rootViewController = nil
        self.window = nil
        mode = nil
    }

    private func setContentHidden(_ hidden: Bool, in scene: UIWindowScene) {
        for other in scene.windows where other !== window {
            other.accessibilityElementsHidden = hidden
        }
    }
}

/// Decide cosa copre l'app: il blocco quando serve, la copertura quando non è in primo piano.
private struct SecurityCoverModifier: ViewModifier {
    let lock: AppLock
    let session: AppSession
    @Environment(\.scenePhase) private var scenePhase
    @State private var cover = CoverWindow()

    /// Il blocco vale solo quando ci sono dati da proteggere.
    private var protectsContent: Bool {
        switch session.state {
        case .starting, .misconfigured, .signedOut: false
        case .verifyingEmail, .settingUpSalon, .loadFailed, .ready: true
        }
    }

    private var mode: CoverWindow.Mode? {
        if lock.isLocked && protectsContent { return .lock }
        if scenePhase != .active { return .privacy }
        return nil
    }

    func body(content: Content) -> some View {
        content
            .environment(lock)
            .onAppear { update(mode) }
            .onChange(of: mode) { _, newMode in update(newMode) }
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

    private func update(_ mode: CoverWindow.Mode?) {
        if let mode {
            cover.show(mode, lock: lock, session: session)
        } else {
            cover.hide()
        }
    }
}

extension View {
    /// Blocco con Face ID e copertura nel multitasking (regola 7 di AGENTS.md).
    func securityCover(lock: AppLock, session: AppSession) -> some View {
        modifier(SecurityCoverModifier(lock: lock, session: session))
    }
}
