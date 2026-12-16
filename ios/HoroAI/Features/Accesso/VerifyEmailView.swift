import SwiftUI

/// Dopo "Crea account": si entra solo con l'email confermata.
/// Anche le regole del database rifiutano chi non l'ha confermata.
struct VerifyEmailView: View {
    let email: String
    @Environment(AppSession.self) private var session
    @Environment(\.scenePhase) private var scenePhase

    @State private var isChecking = false
    @State private var isSending = false
    @State private var message: String?
    @State private var messageTone: FormMessage.Tone = .info

    var body: some View {
        NavigationStack {
            AccessScaffold(
                title: "Conferma la tua email",
                subtitle: "Ti abbiamo mandato un link a \(email). Aprilo dal telefono o dal computer, poi torna qui."
            ) {
                VStack(alignment: .leading, spacing: HoroSpacing.l) {
                    GlassCard {
                        HStack(alignment: .top, spacing: HoroSpacing.m + 2) {
                            Image(systemName: "envelope.badge")
                                .font(.title2)
                                .foregroundStyle(HoroColor.goldIcon)
                                .frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
                                .accessibilityHidden(true)
                            Text("Serve a proteggere i dati delle tue clienti: solo chi controlla questa email può entrare nel salone.")
                                .font(HoroFont.bodySmall)
                                .foregroundStyle(HoroColor.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if let message {
                        FormMessage(text: message, tone: messageTone)
                    }
                }
            } actions: {
                Button(action: check) {
                    BusyLabel(title: "Ho confermato", isBusy: isChecking)
                }
                .buttonStyle(.horoGold)
                .disabled(isChecking)

                HStack {
                    Button("Invia di nuovo", action: resend)
                        .buttonStyle(.horoLink)
                        .disabled(isSending)
                    Spacer()
                    Button("Usa un'altra email") { session.signOut() }
                        .buttonStyle(.horoLink)
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // Tornando dalla posta, controlla da solo.
            if phase == .active { silentCheck() }
        }
    }

    private func check() {
        guard !isChecking else { return }
        isChecking = true
        message = nil
        Task {
            do throws(AccountError) {
                let verified = try await session.checkEmailVerified()
                if !verified {
                    messageTone = .error
                    message = String(localized: "Non risulta ancora confermata. Controlla anche nella posta indesiderata.")
                }
            } catch {
                messageTone = .error
                message = error.message
            }
            isChecking = false
        }
    }

    private func silentCheck() {
        guard !isChecking else { return }
        Task { _ = try? await session.checkEmailVerified() }
    }

    private func resend() {
        guard !isSending else { return }
        isSending = true
        message = nil
        Task {
            do throws(AccountError) {
                try await session.resendVerificationEmail()
                messageTone = .info
                message = String(localized: "Email inviata di nuovo.")
            } catch {
                messageTone = .error
                message = error.message
            }
            isSending = false
        }
    }
}

#if DEBUG
#Preview {
    VerifyEmailView(email: "giulia@example.com")
        .environment(AppSession.preview(signedIn: false))
}
#endif
