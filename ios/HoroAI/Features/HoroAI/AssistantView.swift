import SwiftUI

/// Horo AI: si apre dalla stella nella barra o da "Chiedi" nella scheda cliente.
/// Chiede al server solo con dati tecnici; la conversazione resta su questo telefono.
struct AssistantView: View {
    @State private var model: AssistantModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isFieldFocused: Bool
    private let userFirstName: String?

    init(model: AssistantModel, userFirstName: String?) {
        _model = State(initialValue: model)
        self.userFirstName = userFirstName
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            conversation
            inputBar
        }
        .background { HaloBackground() }
        .presentationCornerRadius(44)
        .onDisappear { model.stop() }
    }

    // MARK: Testata

    private var header: some View {
        HStack(spacing: HoroSpacing.m) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(HoroColor.ink)
                    .frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
                    .glassEffect(.regular.tint(.white.opacity(0.35)).interactive(), in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Chiudi Horo AI")

            HStack(spacing: 6) {
                Sparkle()
                    .fill(HoroColor.goldIcon)
                    .frame(width: 18, height: 18)
                    .accessibilityHidden(true)
                Text("Horo AI")
                    .font(HoroFont.rowTitle)
                    .foregroundStyle(HoroColor.ink)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity)

            Color.clear.frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, HoroSpacing.l)
        .padding(.top, HoroSpacing.l)
        .padding(.bottom, HoroSpacing.s)
    }

    // MARK: Conversazione

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: HoroSpacing.m) {
                    if model.isEmpty {
                        emptyState
                    }
                    ForEach(model.messages) { message in
                        MessageBubble(message: message)
                            .id(message.id)
                    }
                    if model.isWaiting {
                        TypingIndicator()
                            .id("typing")
                    }
                    if let error = model.error {
                        Label(error.message, systemImage: "exclamationmark.circle")
                            .font(HoroFont.caption)
                            .foregroundStyle(HoroColor.statusBadText)
                            .padding(.horizontal, HoroSpacing.xs)
                            .id("error")
                    }
                    if let remaining = model.remainingToday, remaining <= 5 {
                        Text(remaining == 1 ? "Ti resta 1 domanda oggi." : "Ti restano \(remaining) domande oggi.")
                            .font(HoroFont.caption)
                            .foregroundStyle(HoroColor.ink2)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, HoroSpacing.screen - 2)
                .padding(.vertical, HoroSpacing.s)
            }
            .scrollDismissesKeyboard(.interactively)
            .defaultScrollAnchor(model.isEmpty ? .top : .bottom)
            .onChange(of: model.messages.count) { scrollToEnd(proxy) }
            .onChange(of: model.isWaiting) { scrollToEnd(proxy) }
        }
    }

    private func scrollToEnd(_ proxy: ScrollViewProxy) {
        let target: AnyHashable? = model.isWaiting ? AnyHashable("typing") : model.messages.last.map { AnyHashable($0.id) }
        guard let target else { return }
        withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0)) {
            proxy.scrollTo(target, anchor: .bottom)
        }
    }

    private var hello: String {
        if let name = model.clientFirstName {
            return String(localized: "Cosa ti serve per \(name)?")
        }
        if let userFirstName, !userFirstName.isEmpty {
            return String(localized: "Cosa ti serve, \(userFirstName)?")
        }
        return String(localized: "Cosa ti serve?")
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.l) {
            VStack(alignment: .leading, spacing: 6) {
                Text(hello)
                    .font(HoroFont.pageTitle)
                    .tracking(HoroFont.Tracking.pageTitle)
                    .foregroundStyle(HoroColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Chiedi una formula, una miscela o un consiglio su una cliente. Le proposte restano bozze finché non le verifichi.")
                    .font(HoroFont.bodySmall)
                    .foregroundStyle(HoroColor.ink2)
                Text("Horo AI riceve solo dati tecnici come toni e percentuali. Non scrivere nomi o numeri di telefono.")
                    .font(HoroFont.caption)
                    .foregroundStyle(HoroColor.ink3)
            }
            .padding(.top, HoroSpacing.m)
            .padding(.horizontal, 2)

            VStack(spacing: HoroSpacing.s) {
                ForEach(model.suggestions) { suggestion in
                    Button {
                        model.ask(suggestion)
                    } label: {
                        HStack(spacing: 10) {
                            Sparkle()
                                .fill(HoroColor.goldIcon)
                                .frame(width: 18, height: 18)
                                .accessibilityHidden(true)
                            Text(suggestion.title)
                                .font(HoroFont.body)
                                .foregroundStyle(HoroColor.ink)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, HoroSpacing.l)
                        .padding(.vertical, HoroSpacing.m)
                        .frame(minHeight: 52)
                        .contentShape(.rect(cornerRadius: HoroRadius.tile))
                        .glassEffect(.regular.tint(.white.opacity(0.35)).interactive(), in: .rect(cornerRadius: HoroRadius.tile))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Chiede a Horo AI")
                }
            }
        }
    }

    // MARK: Campo di testo

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 6) {
            TextField("Chiedi a Horo AI", text: $model.draft, axis: .vertical)
                .font(HoroFont.input)
                .foregroundStyle(HoroColor.ink)
                .lineLimit(1...4)
                .focused($isFieldFocused)
                .submitLabel(.send)
                .onSubmit { model.send() }
                .padding(.vertical, 12)
                .accessibilityLabel("Scrivi a Horo AI")

            Button {
                model.send()
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(HoroColor.ink)
                    .frame(width: 36, height: 36)
                    .background {
                        if model.canSend {
                            Circle().fill(HoroColor.goldMetal)
                        } else {
                            Circle().fill(HoroColor.fill1)
                        }
                    }
                    .frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .disabled(!model.canSend)
            .opacity(model.canSend ? 1 : 0.6)
            .accessibilityLabel("Invia")
        }
        .padding(.leading, HoroSpacing.l)
        .padding(.trailing, 2)
        .glassEffect(.regular.tint(.white.opacity(0.35)).interactive(), in: .rect(cornerRadius: 23))
        .padding(.horizontal, HoroSpacing.m)
        .padding(.top, HoroSpacing.s)
        .padding(.bottom, HoroSpacing.m)
    }
}

/// Una bolla: le tue domande scure a destra, le risposte bianche a sinistra.
private struct MessageBubble: View {
    let message: AssistantModel.Message

    private var isMine: Bool { message.role == .user }

    var body: some View {
        HStack {
            if isMine { Spacer(minLength: 40) }
            Text(message.text)
                .font(HoroFont.body)
                .lineSpacing(3)
                .foregroundStyle(isMine ? HoroColor.onInk : HoroColor.ink)
                .textSelection(.enabled)
                .padding(.horizontal, 15)
                .padding(.vertical, 11)
                .background {
                    UnevenRoundedRectangle(
                        topLeadingRadius: 20,
                        bottomLeadingRadius: isMine ? 20 : 6,
                        bottomTrailingRadius: isMine ? 6 : 20,
                        topTrailingRadius: 20
                    )
                    .fill(isMine ? HoroColor.ink : Color.white)
                    .shadow(color: isMine ? .clear : Color(hex: 0x483616, opacity: 0.08), radius: 9, y: 6)
                }
            if !isMine { Spacer(minLength: 40) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isMine ? "Tu: \(message.text)" : "Horo AI: \(message.text)")
    }
}

/// Tre puntini dorati mentre Horo AI risponde. Fermi con "Riduci movimento".
private struct TypingIndicator: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(HoroColor.goldIcon)
                        .frame(width: 7, height: 7)
                        .opacity(reduceMotion ? 0.8 : 0.35 + 0.65 * abs(sin((time * 2.4) - Double(index) * 0.6)))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background {
                UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 6, bottomTrailingRadius: 20, topTrailingRadius: 20)
                    .fill(Color.white)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Horo AI sta scrivendo")
    }
}

#if DEBUG
#Preview {
    AssistantView(
        model: AssistantModel(service: FakeAssistantService(), salonID: "salon-demo", client: nil),
        userFirstName: "Giulia"
    )
}
#endif
