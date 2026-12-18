import SwiftUI

/// Elimina account: spiega cosa si cancella, chiede la password e una conferma finale.
/// La cancellazione la fa il server; poi l'app esce dall'account.
struct DeleteAccountView: View {
    /// Il salone aperto, per spiegare cosa succede ai suoi dati.
    let salon: SalonProfile?

    @Environment(AppSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var isConfirmPresented = false
    @State private var isDeleting = false
    @State private var error: PrivacyError?
    /// Chi accede con Apple conferma con l'ID Apple; la conferma resta qui finché non dice sì.
    @State private var appleCredential: AppleCredential?

    private var usesApple: Bool { session.user?.signsInWithApple == true }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: HoroSpacing.screen) {
                    Text(consequences)
                        .font(HoroFont.body)
                        .foregroundStyle(HoroColor.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    HoroTip(text: String(localized: "Se vuoi conservare i dati di una cliente, prima aprila e usa Esporta i dati."))

                    if usesApple {
                        appleConfirmation
                    } else {
                        passwordConfirmation
                    }
                }
                .padding(.horizontal, HoroSpacing.screen)
                .padding(.vertical, HoroSpacing.l)
            }
            .background { HaloBackground() }
            .navigationTitle("Elimina account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Annulla") { dismiss() }
                        .disabled(isDeleting)
                }
            }
            .confirmationDialog("Eliminare l'account per sempre?", isPresented: $isConfirmPresented, titleVisibility: .visible) {
                Button("Sì, elimina l'account", role: .destructive) { delete() }
                Button("Annulla", role: .cancel) { appleCredential = nil }
            } message: {
                Text("Non si può annullare.")
            }
            .interactiveDismissDisabled(isDeleting)
        }
    }

    private var passwordConfirmation: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.screen) {
            HoroField(
                label: "Password",
                text: $password,
                kind: .password,
                hint: "Per sicurezza, inserisci la password del tuo account.",
                error: error?.message
            )

            Button(role: .destructive) {
                isConfirmPresented = true
            } label: {
                BusyLabel(title: "Elimina per sempre", isBusy: isDeleting, tint: HoroColor.onInk)
                    .font(HoroFont.button)
                    .foregroundStyle(HoroColor.onInk)
                    .frame(maxWidth: .infinity, minHeight: HoroSize.control)
                    .background(HoroColor.statusBadText, in: .capsule)
            }
            .buttonStyle(.plain)
            .disabled(password.isEmpty || isDeleting)
            .opacity(password.isEmpty ? 0.5 : 1)
        }
    }

    private var appleConfirmation: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.m) {
            Text("Accedi con Apple: per sicurezza conferma con il tuo ID Apple. Poi ti chiediamo un'ultima conferma.")
                .font(HoroFont.bodySmall)
                .foregroundStyle(HoroColor.ink2)
                .fixedSize(horizontal: false, vertical: true)
            if let error {
                FormMessage(text: error.message)
            }
            if isDeleting {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: HoroSize.control)
                    .accessibilityLabel("Eliminazione in corso")
            } else {
                AppleSignInButton(purpose: .confirm) { credential in
                    error = nil
                    appleCredential = credential
                    isConfirmPresented = true
                } onError: { accountError in
                    error = .account(accountError)
                }
            }
        }
    }

    private var consequences: String {
        guard let salon else {
            return String(localized: "Si cancellano per sempre il tuo account e i tuoi dati.")
        }
        if salon.isOwner {
            return String(localized: "Si cancellano per sempre il tuo account e il salone «\(salon.name)» con tutte le clienti, le formule, le ricette e i timer.")
        }
        return String(localized: "Si cancella per sempre il tuo account ed esci dal salone «\(salon.name)». Le schede delle clienti restano al titolare.")
    }

    private func delete() {
        isDeleting = true
        error = nil
        Task {
            do throws(PrivacyError) {
                if usesApple {
                    guard let appleCredential else {
                        isDeleting = false
                        return
                    }
                    try await session.deleteAccount(apple: appleCredential)
                } else {
                    try await session.deleteAccount(password: password)
                }
                // La sessione è chiusa: l'app torna al Benvenuto da sola.
            } catch {
                isDeleting = false
                appleCredential = nil
                self.error = error
            }
        }
    }
}

#if DEBUG
#Preview {
    DeleteAccountView(salon: SalonProfile(name: "Salone Aurora", workMode: .solo, jobRole: .colorist, isOwner: true))
        .environment(AppSession.preview())
}
#endif
