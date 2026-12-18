import SwiftUI

/// Campo di testo del design system: etichetta sopra, campo in vetro,
/// messaggio sotto (aiuto in grigio, errore in rosso).
struct HoroField: View {
    enum Kind {
        case name
        case email
        case password
        case newPassword
        case organization
        /// Codici da copiare: maiuscole, niente correzioni automatiche.
        case code
    }

    let label: LocalizedStringKey
    @Binding var text: String
    var kind: Kind = .name
    var hint: LocalizedStringKey?
    var error: String?

    @State private var isRevealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.s) {
            Text(label)
                .font(HoroFont.bodyStrong)
                .foregroundStyle(HoroColor.ink)

            HStack(spacing: HoroSpacing.xs) {
                input
                    .font(HoroFont.rowTitle)
                    .foregroundStyle(HoroColor.ink)
                    .frame(maxWidth: .infinity, minHeight: HoroSize.control)
                    .accessibilityLabel(Text(label))
                    .accessibilityHint(hint.map { Text($0) } ?? Text(""))

                if isPassword {
                    Button {
                        isRevealed.toggle()
                    } label: {
                        Image(systemName: isRevealed ? "eye.slash" : "eye")
                            .font(.body)
                            .foregroundStyle(HoroColor.ink2)
                            .frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
                    }
                    .accessibilityLabel(isRevealed ? "Nascondi password" : "Mostra password")
                }
            }
            .padding(.leading, HoroSpacing.l + 2)
            .padding(.trailing, isPassword ? HoroSpacing.xs : HoroSpacing.l + 2)
            .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.tip))
            .overlay {
                RoundedRectangle(cornerRadius: HoroRadius.tip)
                    .strokeBorder(error == nil ? Color.clear : HoroColor.statusBad, lineWidth: 1.5)
            }

            if let error {
                Text(error)
                    .font(HoroFont.caption)
                    .foregroundStyle(HoroColor.statusBadText)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let hint {
                Text(hint)
                    .font(HoroFont.caption)
                    .foregroundStyle(HoroColor.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
        }
    }

    private var isPassword: Bool {
        kind == .password || kind == .newPassword
    }

    /// Nei test automatici l'iPhone non deve proporre password generate:
    /// coprirebbero il testo scritto dal test.
    private func autoFill(_ type: UITextContentType) -> UITextContentType? {
        #if DEBUG
        if UITestSession.isRunning { return nil }
        #endif
        return type
    }

    @ViewBuilder
    private var input: some View {
        switch kind {
        case .password, .newPassword:
            Group {
                if isRevealed {
                    TextField("", text: $text)
                } else {
                    SecureField("", text: $text)
                }
            }
            .textContentType(autoFill(kind == .newPassword ? .newPassword : .password))
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        case .email:
            TextField("", text: $text)
                .textContentType(autoFill(.username))
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .name:
            TextField("", text: $text)
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
        case .organization:
            TextField("", text: $text)
                .textContentType(.organizationName)
                .textInputAutocapitalization(.words)
        case .code:
            TextField("", text: $text)
                .textContentType(.oneTimeCode)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .monospaced()
        }
    }
}

/// Riquadro per i messaggi di esito sotto un modulo.
struct FormMessage: View {
    enum Tone {
        case error
        case info
    }

    let text: String
    var tone: Tone = .error

    var body: some View {
        HStack(alignment: .top, spacing: HoroSpacing.s + 2) {
            Image(systemName: tone == .error ? "exclamationmark.circle" : "checkmark.circle")
                .foregroundStyle(tone == .error ? HoroColor.statusBadText : HoroColor.statusGoodText)
                .accessibilityHidden(true)
            Text(text)
                .font(HoroFont.bodySmall)
                .foregroundStyle(HoroColor.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(HoroSpacing.m + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            (tone == .error ? HoroColor.statusBad : HoroColor.statusGood).opacity(0.1),
            in: .rect(cornerRadius: HoroRadius.tip)
        )
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    @Previewable @State var email = ""
    @Previewable @State var password = "abc"
    VStack(spacing: HoroSpacing.l) {
        HoroField(label: "Email", text: $email, kind: .email)
        HoroField(label: "Password", text: $password, kind: .newPassword, hint: "Almeno 8 caratteri, con una lettera minuscola e un numero.")
        FormMessage(text: "Email o password non corretti.")
    }
    .padding()
    .background { HaloBackground() }
}
