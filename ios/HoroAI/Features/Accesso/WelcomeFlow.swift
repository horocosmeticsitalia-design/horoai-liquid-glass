import SwiftUI

/// Percorso di chi non ha fatto l'accesso: Benvenuto (A02) e, da lì,
/// Accedi (A03), Crea account (A04) e Recupera l'accesso (A05).
struct WelcomeFlow: View {
    enum Route: Hashable {
        case signIn
        case signUp
        case passwordReset
    }

    @State private var path: [Route] = []

    var body: some View {
        NavigationStack(path: $path) {
            WelcomeView(path: $path)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .signIn: SignInView(path: $path)
                    case .signUp: SignUpView(path: $path)
                    case .passwordReset: PasswordResetView()
                    }
                }
        }
        .tint(HoroColor.ink)
    }
}

/// A02 · Benvenuto.
struct WelcomeView: View {
    @Binding var path: [WelcomeFlow.Route]
    @Environment(AppSession.self) private var session
    @State private var isBusy = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: HoroSpacing.section) {
            Spacer(minLength: HoroSpacing.section)
            BrandMark(size: 112)
            VStack(spacing: HoroSpacing.m) {
                Text("Il tuo banco colore, sempre con te")
                    .font(HoroFont.sectionTitle)
                    .tracking(HoroFont.Tracking.sectionTitle)
                    .foregroundStyle(HoroColor.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text("Formule, timer e storico delle clienti in un posto solo. Le proposte di Horo AI le verifichi sempre tu.")
                    .font(HoroFont.body)
                    .foregroundStyle(HoroColor.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: HoroSpacing.section)
            VStack(spacing: HoroSpacing.m) {
                if let errorMessage {
                    FormMessage(text: errorMessage)
                }
                Button("Inizia") { path.append(.signUp) }
                    .buttonStyle(.horoGold)
                AppleSignInButton { credential in
                    signIn(with: credential)
                } onError: { error in
                    errorMessage = error.message
                }
                .disabled(isBusy)
                .overlay {
                    if isBusy {
                        ProgressView()
                            .tint(.white)
                            .accessibilityLabel("Attendi")
                    }
                }
                Button("Accedi con email") { path.append(.signIn) }
                    .buttonStyle(.horoInk)
                Text("Continuando con Apple accetti le condizioni d'uso e l'informativa sulla privacy.")
                    .font(HoroFont.caption)
                    .foregroundStyle(HoroColor.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, HoroSpacing.screen)
        .padding(.bottom, HoroSpacing.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { HaloBackground() }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func signIn(with credential: AppleCredential) {
        guard !isBusy else { return }
        isBusy = true
        errorMessage = nil
        Task {
            do throws(AccountError) {
                try await session.signInWithApple(credential)
            } catch {
                errorMessage = error.message
            }
            isBusy = false
        }
    }
}

/// A03 · Accedi.
struct SignInView: View {
    @Binding var path: [WelcomeFlow.Route]
    @Environment(AppSession.self) private var session

    @State private var email = ""
    @State private var password = ""
    @State private var isBusy = false
    @State private var errorMessage: String?
    @FocusState private var focus: Field?

    private enum Field { case email, password }

    var body: some View {
        AccessScaffold(title: "Accedi", subtitle: "Con l'account del tuo salone.") {
            VStack(alignment: .leading, spacing: HoroSpacing.l + 2) {
                HoroField(label: "Email", text: $email, kind: .email)
                    .focused($focus, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { focus = .password }
                HoroField(label: "Password", text: $password, kind: .password)
                    .focused($focus, equals: .password)
                    .submitLabel(.go)
                    .onSubmit(submit)
                if let errorMessage {
                    FormMessage(text: errorMessage)
                }
                Button("Hai dimenticato la password?") { path.append(.passwordReset) }
                    .buttonStyle(.horoLink)
            }
        } actions: {
            Button(action: submit) {
                BusyLabel(title: "Accedi", isBusy: isBusy)
            }
            .buttonStyle(.horoGold)
            .disabled(isBusy || !canSubmit)
        }
    }

    private var canSubmit: Bool {
        AccountValidation.isValidEmail(email) && !password.isEmpty
    }

    private func submit() {
        guard canSubmit, !isBusy else { return }
        focus = nil
        isBusy = true
        errorMessage = nil
        Task {
            do throws(AccountError) {
                try await session.signIn(email: email, password: password)
            } catch {
                errorMessage = error.message
                password = ""
            }
            isBusy = false
        }
    }
}

/// A04 · Crea account.
struct SignUpView: View {
    @Binding var path: [WelcomeFlow.Route]
    @Environment(AppSession.self) private var session

    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var acceptsTerms = false
    @State private var isBusy = false
    @State private var showsErrors = false
    @State private var errorMessage: String?
    @FocusState private var focus: Field?

    private enum Field { case name, email, password }

    var body: some View {
        AccessScaffold(title: "Crea account", subtitle: "Solo nome, email e password. Il resto dopo, se vuoi.") {
            VStack(alignment: .leading, spacing: HoroSpacing.l + 2) {
                HoroField(label: "Nome", text: $name, kind: .name, error: nameError)
                    .focused($focus, equals: .name)
                    .submitLabel(.next)
                    .onSubmit { focus = .email }
                HoroField(label: "Email", text: $email, kind: .email, error: emailError)
                    .focused($focus, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { focus = .password }
                HoroField(
                    label: "Password",
                    text: $password,
                    kind: .newPassword,
                    hint: "Almeno 8 caratteri, con una lettera minuscola e un numero.",
                    error: passwordError
                )
                .focused($focus, equals: .password)
                .submitLabel(.done)
                .onSubmit { focus = nil }

                Toggle(isOn: $acceptsTerms) {
                    Text("Accetto le condizioni d'uso e l'informativa sulla privacy")
                        .font(HoroFont.body)
                        .foregroundStyle(HoroColor.ink)
                }
                .tint(HoroColor.goldDeep)
                .frame(minHeight: HoroSize.touchMin)

                Text("Fotocamera, microfono e notifiche non li chiediamo adesso: solo quando li usi la prima volta.")
                    .font(HoroFont.caption)
                    .foregroundStyle(HoroColor.ink2)
                    .fixedSize(horizontal: false, vertical: true)

                if let errorMessage {
                    FormMessage(text: errorMessage)
                }

                HStack(spacing: HoroSpacing.xs) {
                    Text("Hai già un account?")
                        .font(HoroFont.body)
                        .foregroundStyle(HoroColor.ink2)
                    Button("Accedi") { path = [.signIn] }
                        .buttonStyle(.horoLink)
                }
            }
        } actions: {
            Button(action: submit) {
                BusyLabel(title: "Crea account", isBusy: isBusy)
            }
            .buttonStyle(.horoGold)
            .disabled(isBusy || !acceptsTerms)
        }
    }

    private var nameError: String? {
        showsErrors && !AccountValidation.isValidName(name)
            ? String(localized: "Scrivi il tuo nome.") : nil
    }

    private var emailError: String? {
        showsErrors && !AccountValidation.isValidEmail(email)
            ? AccountError.invalidEmail.message : nil
    }

    private var passwordError: String? {
        showsErrors && !AccountValidation.isValidPassword(password)
            ? AccountError.weakPassword.message : nil
    }

    private func submit() {
        guard !isBusy, acceptsTerms else { return }
        showsErrors = true
        errorMessage = nil
        guard nameError == nil, emailError == nil, passwordError == nil else { return }
        focus = nil
        isBusy = true
        Task {
            do throws(AccountError) {
                try await session.signUp(name: name, email: email, password: password)
            } catch {
                errorMessage = error.message
            }
            isBusy = false
        }
    }
}

/// A05 · Recupera l'accesso. Il messaggio è lo stesso che l'email esista o no.
struct PasswordResetView: View {
    @Environment(AppSession.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var email = ""
    @State private var isBusy = false
    @State private var wasSent = false
    @State private var errorMessage: String?

    var body: some View {
        AccessScaffold(title: "Recupera l'accesso", subtitle: "Ti mandiamo un link per scegliere una nuova password.") {
            VStack(alignment: .leading, spacing: HoroSpacing.l + 2) {
                HoroField(label: "Email del salone", text: $email, kind: .email)
                    .submitLabel(.send)
                    .onSubmit(submit)
                if wasSent {
                    FormMessage(
                        text: String(localized: "Se l'indirizzo è registrato, riceverai un link per reimpostare la password. Controlla anche nella posta indesiderata."),
                        tone: .info
                    )
                }
                if let errorMessage {
                    FormMessage(text: errorMessage)
                }
            }
        } actions: {
            if wasSent {
                Button("Torna all'accesso") { dismiss() }
                    .buttonStyle(.horoGold)
                Button("Invia di nuovo", action: submit)
                    .buttonStyle(.horoLink)
                    .disabled(isBusy)
            } else {
                Button(action: submit) {
                    BusyLabel(title: "Invia il link", isBusy: isBusy)
                }
                .buttonStyle(.horoGold)
                .disabled(isBusy || !AccountValidation.isValidEmail(email))
            }
        }
    }

    private func submit() {
        guard !isBusy, AccountValidation.isValidEmail(email) else { return }
        isBusy = true
        errorMessage = nil
        Task {
            do throws(AccountError) {
                try await session.sendPasswordReset(email: email)
                wasSent = true
            } catch {
                errorMessage = error.message
            }
            isBusy = false
        }
    }
}

#if DEBUG
#Preview {
    WelcomeFlow()
        .environment(AppSession.preview(signedIn: false))
}
#endif
