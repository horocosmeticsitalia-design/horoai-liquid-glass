import SwiftUI

/// Variante della formula (A2): le quantità usate davvero, con il motivo.
/// Cambiano solo i grammi: toni, volumi dell'ossidante e tempi restano quelli previsti,
/// e la formula prevista resta salvata com'era. Prima della conferma si vedono le differenze.
struct VariantEditorView: View {
    let service: ServiceRecord
    let planned: Formula
    let clientID: String
    let history: ServiceHistory
    let isOwner: Bool
    /// Chiamata quando la registrazione è partita: il dettaglio della visita dice com'è andata.
    let onFinished: (ApplicationChange, ApplicationSaveOutcome) -> Void

    @Environment(ClientsModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var colorGrams: [Int]
    @State private var oxidantGrams: Int
    @State private var reason: String
    @State private var isSaving = false
    @State private var isConfirming = false
    @State private var errorText: String?
    @FocusState private var isReasonFocused: Bool

    /// Motivi frequenti, per scrivere meno con le mani occupate. Si possono correggere dopo.
    static let quickReasons = [
        String(localized: "Serviva più prodotto"),
        String(localized: "Bastava meno prodotto"),
        String(localized: "Più capelli bianchi del previsto"),
        String(localized: "Richiesta della cliente"),
    ]

    /// Passo dei grammi, come nella proposta della formula.
    static let step = 5

    init(
        service: ServiceRecord,
        planned: Formula,
        clientID: String,
        history: ServiceHistory,
        isOwner: Bool,
        onFinished: @escaping (ApplicationChange, ApplicationSaveOutcome) -> Void
    ) {
        self.service = service
        self.planned = planned
        self.clientID = clientID
        self.history = history
        self.isOwner = isOwner
        self.onFinished = onFinished
        // Una variazione da completare riparte da dov'era rimasta, altrimenti dalla prevista.
        let draft = service.application?.kind == .draft ? service.application : nil
        let draftGrams = draft.map(\.colorGrams).flatMap { $0.count == planned.colors.count ? $0 : nil }
        _colorGrams = State(initialValue: draftGrams ?? planned.colors.map(\.grams))
        _oxidantGrams = State(initialValue: draft?.oxidantGrams ?? planned.oxidantGrams)
        _reason = State(initialValue: draft?.reason ?? "")
    }

    private var variation: FormulaVariation {
        FormulaVariation(planned: planned, colorGrams: colorGrams, oxidantGrams: oxidantGrams)
    }

    private var cleanReason: String? { ApplicationRules.normalizedReason(reason) }
    private var isReasonTooLong: Bool { !ApplicationRules.isValidReasonLength(reason) }
    private var canConfirm: Bool { !variation.isEmpty && cleanReason != nil && !isReasonTooLong && !isSaving }
    private var canSaveDraft: Bool { !variation.isEmpty && !isReasonTooLong && !isSaving }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HoroSpacing.screen) {
                Text("Cambia solo le quantità che hai usato davvero. La formula prevista resta salvata com'era.")
                    .font(HoroFont.bodySmall)
                    .foregroundStyle(HoroColor.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                quantitiesCard
                reasonSection
                differencesSection
                if let errorText {
                    FormMessage(text: errorText)
                }
            }
            .disabled(isSaving)
            .padding(.horizontal, HoroSpacing.screen)
            .padding(.top, HoroSpacing.s)
            .padding(.bottom, HoroSpacing.section)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(HoroColor.page)
        .navigationTitle(service.application?.kind == .draft ? String(localized: "Completa la variazione") : String(localized: "Registra una variante"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isSaving)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fine") { isReasonFocused = false }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
    }

    // MARK: Parti della schermata

    private var quantitiesCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: HoroSpacing.xs) {
                Text("Quantità usate")
                    .font(HoroFont.cardTitle)
                    .foregroundStyle(HoroColor.ink)
                    .accessibilityAddTraits(.isHeader)
                ForEach(planned.colors.indices, id: \.self) { index in
                    let portion = planned.colors[index]
                    QuantityRow(
                        title: portion.tone,
                        planned: portion.grams,
                        grams: $colorGrams[index],
                        range: Formula.gramsRange,
                        accessibilityName: String(localized: "Grammi di \(portion.tone)"),
                        lessLabel: String(localized: "Meno \(portion.tone)"),
                        moreLabel: String(localized: "Più \(portion.tone)")
                    ) {
                        ToneSwatch(code: portion.tone, size: 28)
                    }
                    Divider().overlay(HoroColor.fill1)
                }
                QuantityRow(
                    title: String(localized: "Ossidante \(planned.oxidantVol) vol"),
                    planned: planned.oxidantGrams,
                    grams: $oxidantGrams,
                    range: Formula.oxidantGramsRange,
                    accessibilityName: String(localized: "Grammi di ossidante"),
                    lessLabel: String(localized: "Meno ossidante"),
                    moreLabel: String(localized: "Più ossidante")
                ) {
                    LineIcon(systemName: "drop")
                }
            }
        }
    }

    private var reasonSection: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.m) {
            Text("Motivo della variazione")
                .font(HoroFont.cardTitle)
                .foregroundStyle(HoroColor.ink)
                .accessibilityAddTraits(.isHeader)
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: HoroSpacing.s) { reasonChips }
            } else {
                FlowLayout(spacing: HoroSpacing.s) { reasonChips }
            }
            TextField("Oppure scrivi il motivo", text: $reason, axis: .vertical)
                .font(HoroFont.input)
                .lineLimit(2...5)
                .focused($isReasonFocused)
                .padding(.horizontal, HoroSpacing.l)
                .padding(.vertical, HoroSpacing.m)
                .frame(minHeight: HoroSize.touchMin)
                .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))
                .accessibilityLabel("Motivo della variazione")
            if isReasonTooLong {
                Text("Il motivo può avere al massimo \(ApplicationRules.reasonMaxLength) caratteri.")
                    .font(HoroFont.bodyStrong)
                    .foregroundStyle(HoroColor.statusBadText)
            } else {
                Text("Scrivi solo il motivo tecnico, senza nomi o dati sulla salute.")
                    .font(HoroFont.caption)
                    .foregroundStyle(HoroColor.ink2)
            }
        }
    }

    private var reasonChips: some View {
        ForEach(Self.quickReasons, id: \.self) { text in
            ReasonChip(text: text, isSelected: cleanReason == text) {
                reason = text
            }
        }
    }

    /// «Adatta e confronta»: le differenze si vedono prima di confermare.
    private var differencesSection: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.m) {
            Text("Differenze dalla prevista")
                .font(HoroFont.cardTitle)
                .foregroundStyle(HoroColor.ink)
                .accessibilityAddTraits(.isHeader)
            if variation.isEmpty {
                HoroTip(text: String(localized: "Nessuna differenza. Se hai usato la formula prevista, torna indietro e scegli «Applicata come prevista»."))
            } else {
                VStack(spacing: 0) {
                    ForEach(variation.changes) { change in
                        DifferenceRow(change: change)
                    }
                }
                .padding(.horizontal, HoroSpacing.l)
                .padding(.vertical, HoroSpacing.s)
                .background(HoroColor.goldTint, in: .rect(cornerRadius: HoroRadius.tip))
            }
        }
    }

    private var bottomBar: some View {
        VStack(spacing: HoroSpacing.s) {
            if !variation.isEmpty, cleanReason == nil {
                Text("Per confermare scrivi il motivo, oppure salva e completa dopo.")
                    .font(HoroFont.caption)
                    .foregroundStyle(HoroColor.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("Conferma la variante") {
                isReasonFocused = false
                isConfirming = true
            }
            .buttonStyle(.horoGold)
            .disabled(!canConfirm)
            .opacity(canConfirm ? 1 : 0.5)
            // La domanda esce dal pulsante che l'ha aperta.
            .confirmationDialog("Confermi la formula modificata?", isPresented: $isConfirming, titleVisibility: .visible) {
                Button("Conferma") { confirm() }
                Button("Annulla", role: .cancel) {}
            } message: {
                Text("\(variation.summary). La conferma va a tuo nome, con l'ora di adesso, e dopo non si cambia più. La formula prevista resta salvata.")
            }
            Button("Salva e completa dopo", action: saveDraft)
                .buttonStyle(.horoGlass)
                .disabled(!canSaveDraft)
                .opacity(canSaveDraft ? 1 : 0.5)
        }
        .padding(.horizontal, HoroSpacing.screen)
        .padding(.vertical, HoroSpacing.s)
        .background { barBackground }
    }

    /// Fondo della barra: colore della pagina, con una sfumatura sopra.
    /// Il contenuto che scorre sotto svanisce e l'avviso resta leggibile anche con i caratteri grandi.
    private var barBackground: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [HoroColor.page.opacity(0), HoroColor.page], startPoint: .top, endPoint: .bottom)
                .frame(height: HoroSpacing.l)
            HoroColor.page
        }
        .padding(.top, -HoroSpacing.l)
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Salvataggio

    private func confirm() {
        guard let reason = cleanReason else { return }
        save(.modified(colorGrams: colorGrams, oxidantGrams: oxidantGrams, reason: reason))
    }

    private func saveDraft() {
        save(.draft(colorGrams: colorGrams, oxidantGrams: oxidantGrams, reason: cleanReason))
    }

    /// Un secondo tocco non parte finché il primo non finisce. Se il server rifiuta,
    /// grammi e motivo restano sullo schermo e si può riprovare.
    private func save(_ change: ApplicationChange) {
        guard !isSaving else { return }
        isSaving = true
        errorText = nil
        isReasonFocused = false
        // Si controlla la visita com'è adesso: nel frattempo qualcuno potrebbe averla confermata.
        let current = history.services.first { $0.id == service.id } ?? service
        Task {
            do throws(DataError) {
                let outcome = try await model.recordApplication(change, on: current, clientID: clientID, isOwner: isOwner)
                isSaving = false
                onFinished(change, outcome)
            } catch {
                isSaving = false
                errorText = VisitFeedback(error: error).text
            }
        }
    }
}

/// Una quantità della variante: nome, grammi previsti e differenza, poi meno e più.
/// Con i caratteri molto grandi i pulsanti vanno sotto il nome.
private struct QuantityRow<Leading: View>: View {
    let title: String
    let planned: Int
    @Binding var grams: Int
    let range: ClosedRange<Int>
    let accessibilityName: String
    let lessLabel: String
    let moreLabel: String
    @ViewBuilder var leading: Leading
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: HoroSpacing.s))
            : AnyLayout(HStackLayout(spacing: HoroSpacing.s))
        layout {
            HStack(spacing: HoroSpacing.m) {
                leading.frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(HoroFont.listTitle)
                        .foregroundStyle(HoroColor.ink)
                    Text(detail)
                        .font(HoroFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(grams == planned ? HoroColor.ink2 : HoroColor.goldText)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "\(title), previsti \(planned) grammi"))
            .accessibilityValue(FormulaVariation.spokenDifference(grams - planned))
            GramsStepper(
                grams: $grams,
                title: nil,
                accessibilityName: accessibilityName,
                lessLabel: lessLabel,
                moreLabel: moreLabel,
                range: range,
                step: VariantEditorView.step
            )
        }
        .padding(.vertical, HoroSpacing.xs)
    }

    private var detail: String {
        let plannedText = String(localized: "Previsti \(planned) g")
        return grams == planned ? plannedText : "\(plannedText) · \(FormulaVariation.signedGrams(grams - planned))"
    }
}

/// Una differenza dalla prevista: nome, grammi previsti e usati, differenza.
/// Con i caratteri molto grandi i grammi vanno sotto il nome, che così non si spezza.
private struct DifferenceRow: View {
    let change: FormulaVariation.Component
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: HoroSpacing.s))
        layout {
            Text(change.name)
                .font(HoroFont.bodyStrong)
                .foregroundStyle(HoroColor.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: HoroSpacing.s) {
                Text(verbatim: "\(change.planned) g → \(change.applied) g")
                    .font(HoroFont.bodySmall)
                    .monospacedDigit()
                    .foregroundStyle(HoroColor.ink2)
                Text(verbatim: FormulaVariation.signedGrams(change.difference))
                    .font(HoroFont.bodyStrong)
                    .monospacedDigit()
                    .foregroundStyle(HoroColor.goldText)
            }
        }
        .frame(minHeight: 36)
        .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? HoroSpacing.xs : 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "\(change.name): da \(change.planned) a \(change.applied) grammi, \(FormulaVariation.spokenDifference(change.difference))"))
    }
}

/// Un motivo frequente: pillola come quelle dei toni, bianca con bordo quando è scelta.
private struct ReasonChip: View {
    let text: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(HoroFont.bodyStrong)
                .foregroundStyle(HoroColor.ink)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 14)
                .padding(.vertical, HoroSpacing.xs)
                .frame(minHeight: HoroSize.touchMin)
                .background(isSelected ? Color.white : HoroColor.ink.opacity(0.05), in: .capsule)
                .overlay { Capsule().strokeBorder(isSelected ? HoroColor.ink : .clear, lineWidth: 2) }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#if DEBUG
#Preview {
    let model = ClientsModel.preview()
    let history = ServiceHistory()
    history.follow(clientID: "giulia", in: model)
    let service = FakeClientStore.sampleServices["giulia"]?.first
    return NavigationStack {
        if let service, let planned = service.plannedFormula {
            VariantEditorView(service: service, planned: planned, clientID: "giulia", history: history, isOwner: true) { _, _ in }
        }
    }
    .environment(model)
}
#endif
