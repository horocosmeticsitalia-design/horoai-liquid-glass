import SwiftUI

/// Sceglie la schermata in base allo stato dell'accesso.
struct SessionRootView: View {
    @Environment(AppSession.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            switch session.state {
            case .starting:
                LaunchView()
            case .misconfigured:
                LaunchView(message: AccountError.notConfigured.message)
            case .signedOut:
                WelcomeFlow()
            case .verifyingEmail(let email):
                VerifyEmailView(email: email)
            case .settingUpSalon:
                SalonSetupView()
            case .loadFailed(let error):
                LoadFailedView(message: error.message)
            case .ready(let salonID):
                if let store = session.clientStore,
                   let formulaStore = session.formulaStore,
                   let timerStore = session.timerStore,
                   let uid = session.user?.uid {
                    RootView(
                        clients: ClientsModel(store: store, salonID: salonID, uid: uid),
                        formulas: FormulasModel(store: formulaStore, salonID: salonID, uid: uid),
                        timers: TimersModel(store: timerStore, notifier: session.posaNotifier, salonID: salonID, uid: uid)
                    )
                    .id(salonID)
                } else {
                    LaunchView(message: AccountError.notConfigured.message)
                }
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: session.state)
    }
}

/// A01 · Avvio.
struct LaunchView: View {
    var message: String?

    var body: some View {
        VStack(spacing: HoroSpacing.section) {
            Spacer()
            BrandMark(size: 112)
            Text("Il tuo banco colore")
                .font(HoroFont.body)
                .foregroundStyle(HoroColor.ink2)
            Spacer()
            if let message {
                FormMessage(text: message)
            } else {
                ProgressView("Apertura in corso")
                    .font(HoroFont.caption)
                    .foregroundStyle(HoroColor.ink2)
                    .tint(HoroColor.ink2)
            }
        }
        .padding(.horizontal, HoroSpacing.screen)
        .padding(.bottom, HoroSpacing.section)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { HaloBackground() }
    }
}

/// Il salone non si è potuto leggere: si riprova o si esce.
struct LoadFailedView: View {
    let message: String
    @Environment(AppSession.self) private var session
    @State private var isBusy = false

    var body: some View {
        VStack(spacing: HoroSpacing.section) {
            Spacer()
            BrandMark(size: 96)
            FormMessage(text: message)
            Spacer()
            Button {
                isBusy = true
                Task {
                    await session.retry()
                    isBusy = false
                }
            } label: {
                BusyLabel(title: "Riprova", isBusy: isBusy)
            }
            .buttonStyle(.horoGold)
            .disabled(isBusy)
            Button("Esci") { session.signOut() }
                .buttonStyle(.horoLink)
        }
        .padding(.horizontal, HoroSpacing.screen)
        .padding(.bottom, HoroSpacing.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { HaloBackground() }
    }
}

#Preview("Avvio") {
    LaunchView()
}
