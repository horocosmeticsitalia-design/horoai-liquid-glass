import SwiftUI

/// Struttura delle schermate di accesso: aloni, titolo grande con sottotitolo,
/// contenuto che scorre e azione principale sempre visibile in basso.
struct AccessScaffold<Content: View, Actions: View>: View {
    var eyebrow: LocalizedStringKey?
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    @ViewBuilder var content: Content
    @ViewBuilder var actions: Actions

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HoroSpacing.section) {
                VStack(alignment: .leading, spacing: HoroSpacing.s) {
                    if let eyebrow {
                        Text(eyebrow)
                            .font(HoroFont.label)
                            .textCase(.uppercase)
                            .tracking(0.6)
                            .foregroundStyle(HoroColor.goldText)
                    }
                    Text(title)
                        .font(HoroFont.greeting)
                        .tracking(HoroFont.Tracking.greeting)
                        .foregroundStyle(HoroColor.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(subtitle)
                        .font(HoroFont.body)
                        .foregroundStyle(HoroColor.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                content
            }
            .padding(.horizontal, HoroSpacing.screen)
            .padding(.top, HoroSpacing.m)
            .padding(.bottom, HoroSpacing.section)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: HoroSpacing.m) {
                actions
            }
            .padding(.horizontal, HoroSpacing.screen)
            .padding(.top, HoroSpacing.m)
            .padding(.bottom, HoroSpacing.s)
        }
        .background { HaloBackground() }
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Marchio Horo AI: scintilla oro in un cerchio di vetro, con la scritta.
struct BrandMark: View {
    var size: CGFloat = 96

    var body: some View {
        VStack(spacing: HoroSpacing.l) {
            Sparkle()
                .fill(HoroColor.goldMetal)
                .frame(width: size * 0.42, height: size * 0.42)
                .frame(width: size, height: size)
                .glassEffect(.regular.tint(.white.opacity(0.35)), in: .circle)

            HStack(spacing: HoroSpacing.s) {
                Text(verbatim: "HORO")
                    .foregroundStyle(HoroColor.ink)
                Text(verbatim: "AI")
                    .foregroundStyle(HoroColor.goldText)
            }
            .font(HoroFont.greeting)
            .tracking(2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Horo AI")
    }
}

/// Pulsante testuale (link) con area di tocco di almeno 44 punti.
struct LinkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(HoroFont.button)
            .foregroundStyle(HoroColor.goldText)
            .frame(minHeight: HoroSize.touchMin)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension ButtonStyle where Self == LinkButtonStyle {
    static var horoLink: LinkButtonStyle { LinkButtonStyle() }
}

/// Contenuto di un pulsante che mostra la rotellina mentre lavora.
struct BusyLabel: View {
    let title: LocalizedStringKey
    let isBusy: Bool
    var tint: Color = HoroColor.ink

    var body: some View {
        ZStack {
            Text(title).opacity(isBusy ? 0 : 1)
            if isBusy {
                ProgressView()
                    .tint(tint)
                    .accessibilityLabel("Attendi")
            }
        }
    }
}
