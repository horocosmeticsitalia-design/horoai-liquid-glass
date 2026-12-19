import SwiftUI

/// "Crea formula" in tre passi: cliente, tono di arrivo, proposta.
/// La proposta è calcolata con regole fisse (`FormulaProposal`), non dall'AI:
/// per questo la chiamiamo "proposta di partenza" e chiediamo di verificarla.
struct CreateFormulaView: View {
    @Environment(ClientsModel.self) private var clients
    @Environment(FormulasModel.self) private var formulas
    @Environment(TimersModel.self) private var timers
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step: Step
    @State private var goesForward = true
    @State private var clientID: String?
    @State private var targetTone: String?
    @State private var grey: GreyCoverage
    @State private var colorGrams: Int
    @State private var query = ""
    @State private var isNamingRecipe = false
    @State private var recipeName = ""
    @State private var saveError: String?
    /// Vero mentre "Avvia posa" aspetta il server: i pulsanti restano spenti, niente doppio invio.
    @State private var isSaving = false
    /// Codici del servizio e del timer: gli stessi per ogni tentativo fatto da questa schermata.
    @State private var posaIDs = PosaRecordIDs()

    enum Step: Int, CaseIterable {
        case client
        case target
        case proposal
    }

    init(request: FormulaRequest) {
        let recipe = request.recipe
        _clientID = State(initialValue: request.clientID)
        _targetTone = State(initialValue: request.targetTone ?? recipe?.formula.colors.first?.tone)
        _grey = State(initialValue: (recipe?.formula.colors.count ?? 0) > 1 ? .half : .none)
        _colorGrams = State(initialValue: recipe.map {
            min(max($0.formula.colorGrams, FormulaProposal.colorGramsRange.lowerBound), FormulaProposal.colorGramsRange.upperBound)
        } ?? FormulaProposal.defaultColorGrams)
        _step = State(initialValue: request.clientID == nil ? .client : request.targetTone == nil ? .target : .proposal)
    }

    private var client: Client? {
        clientID.flatMap(clients.client(id:))
    }

    private var proposal: FormulaProposal? {
        guard let client, let targetTone else { return nil }
        return FormulaProposal(
            baseTone: client.tone,
            targetTone: targetTone,
            grey: grey,
            colorGrams: colorGrams,
            endsHealth: client.health?.ends
        )
    }

    private var canContinue: Bool {
        switch step {
        case .client: client != nil
        case .target: proposal != nil
        case .proposal: true
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ZStack {
                stepContent
                    .id(step)
                    .transition(stepTransition)
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .background { HaloBackground() }
        .safeAreaInset(edge: .bottom, spacing: 0) { footer }
        .overlay(alignment: .bottom) {
            @Bindable var clients = clients
            ToastHost(toast: $clients.toast)
                .padding(.bottom, 92)
        }
        .alert("Salva come ricetta", isPresented: $isNamingRecipe) {
            TextField("Nome della ricetta", text: $recipeName)
            Button("Salva", action: saveRecipe)
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("La ritrovi in Oggi, tra le tue ricette.")
        }
        .onAppear {
            // Con la cliente già scelta si parte dal suo tono attuale.
            if targetTone == nil, let client { targetTone = client.tone }
        }
        .sensoryFeedback(.selection, trigger: targetTone)
        .sensoryFeedback(.selection, trigger: clientID)
    }

    private var stepTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .asymmetric(
            insertion: .move(edge: goesForward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: goesForward ? .leading : .trailing).combined(with: .opacity)
        )
    }

    // MARK: Testata

    private var header: some View {
        HStack {
            Button(step == .client ? String(localized: "Chiudi") : String(localized: "Indietro"), systemImage: step == .client ? "xmark" : "chevron.left") {
                if let previous = Step(rawValue: step.rawValue - 1) {
                    move(to: previous)
                } else {
                    dismiss()
                }
            }
            .labelStyle(.iconOnly)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(HoroColor.ink)
            .frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
            .glassEffect(.regular.interactive(), in: .circle)
            .disabled(isSaving)

            Spacer()
            StepDots(current: step.rawValue, count: Step.allCases.count)
            Spacer()

            Color.clear.frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
        }
        .padding(.horizontal, HoroSpacing.screen)
        .padding(.top, HoroSpacing.s)
        .padding(.bottom, HoroSpacing.m)
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .client: clientStep
        case .target: targetStep
        case .proposal: proposalStep
        }
    }

    // MARK: Passo 1: cliente

    private var clientStep: some View {
        let list = clients.clients(matching: query, filter: .all)
        return ScrollView {
            VStack(alignment: .leading, spacing: HoroSpacing.l) {
                StepTitle("Per chi è la formula?")
                SearchField(text: $query)
                if list.isEmpty {
                    EmptyStateCard(
                        systemImage: "person.crop.circle.badge.plus",
                        title: query.isEmpty ? "Nessuna cliente" : "Nessun risultato",
                        message: query.isEmpty
                            ? "Aggiungi prima una cliente dalla sezione Clienti."
                            : "Controlla come hai scritto il nome."
                    )
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(list.enumerated()), id: \.element.id) { index, item in
                            ClientPickRow(client: item, isSelected: item.id == clientID) {
                                clientID = item.id
                                if targetTone == nil { targetTone = item.tone }
                            }
                            if index < list.count - 1 {
                                Rectangle().fill(HoroColor.fill1).frame(height: 1).padding(.leading, 72)
                            }
                        }
                    }
                    .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))
                }
            }
            .padding(.horizontal, HoroSpacing.screen)
            .padding(.bottom, HoroSpacing.section)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    // MARK: Passo 2: tono di arrivo

    private var targetStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HoroSpacing.l) {
                VStack(alignment: .leading, spacing: HoroSpacing.s) {
                    StepTitle("Che colore vuoi ottenere?")
                    if let client {
                        let tone = HairTone.swatch(for: client.tone)
                        Text("Ora: \(tone.code) \(tone.name). Scegli il tono di arrivo.")
                            .font(HoroFont.bodySmall)
                            .foregroundStyle(HoroColor.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    ForEach(HairTone.catalog) { tone in
                        ToneTile(tone: tone, isSelected: targetTone == tone.code) {
                            targetTone = tone.code
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text("Capelli bianchi")
                        .font(HoroFont.cardTitle)
                        .foregroundStyle(HoroColor.ink)
                        .accessibilityAddTraits(.isHeader)
                    Picker("Capelli bianchi", selection: $grey) {
                        ForEach(GreyCoverage.allCases) { option in
                            Text(verbatim: option.title).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .padding(.horizontal, HoroSpacing.screen)
            .padding(.bottom, HoroSpacing.section)
        }
    }

    // MARK: Passo 3: proposta

    @ViewBuilder
    private var proposalStep: some View {
        if let proposal, let client {
            ScrollView {
                VStack(alignment: .leading, spacing: HoroSpacing.l) {
                    VStack(alignment: .leading, spacing: HoroSpacing.xs) {
                        Text("Proposta di partenza")
                            .textCase(.uppercase)
                            .font(HoroFont.label)
                            .tracking(HoroFont.Tracking.eyebrow)
                            .foregroundStyle(HoroColor.goldText)
                        StepTitle(verbatim: proposal.title)
                    }
                    ProposalHeader(proposal: proposal, clientName: client.fullName)
                    ProposalRows(proposal: proposal, colorGrams: $colorGrams)
                    HoroTip(text: proposal.tip)
                    Text("È una proposta: verificala sulla linea che usi prima di miscelare.")
                        .font(HoroFont.caption)
                        .foregroundStyle(HoroColor.ink2)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                    if let saveError {
                        Text(saveError)
                            .font(HoroFont.bodyStrong)
                            .foregroundStyle(HoroColor.statusBadText)
                    }
                }
                .padding(.horizontal, HoroSpacing.screen)
                .padding(.bottom, HoroSpacing.section)
            }
        }
    }

    // MARK: Pulsanti in basso

    private var footer: some View {
        Group {
            if step == .proposal {
                HStack(spacing: 10) {
                    Button("Salva come ricetta") {
                        recipeName = proposal?.title ?? ""
                        isNamingRecipe = true
                    }
                    .buttonStyle(.horoGlass)
                    Button("Avvia posa · \(proposal?.minutes ?? 0) min", action: saveAndStartPosa)
                        .buttonStyle(.horoGold)
                        .accessibilityHint("Salva la formula nella scheda e avvia il timer")
                }
                // Mentre si salva i pulsanti restano spenti: un secondo tocco non salva di nuovo.
                .disabled(isSaving)
                .opacity(isSaving ? 0.5 : 1)
            } else {
                Button("Avanti") {
                    if let next = Step(rawValue: step.rawValue + 1) { move(to: next) }
                }
                .buttonStyle(.horoGold)
                .disabled(!canContinue)
                .opacity(canContinue ? 1 : 0.5)
            }
        }
        .padding(.horizontal, HoroSpacing.screen)
        .padding(.vertical, HoroSpacing.s)
    }

    // MARK: Azioni

    private func move(to newStep: Step) {
        goesForward = newStep.rawValue > step.rawValue
        saveError = nil
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.4, bounce: 0)) {
            step = newStep
        }
    }

    /// Salva la formula nella scheda e fa partire il timer della posa, in un'unica scrittura.
    /// Se il server rifiuta si resta qui con l'errore: riprovando si usano gli stessi codici,
    /// quindi niente doppioni. Il tono della cliente non cambia.
    private func saveAndStartPosa() {
        guard !isSaving, let proposal, let client else { return }
        isSaving = true
        saveError = nil
        let startedAt = timers.clock()
        Task {
            do throws(DataError) {
                _ = try await formulas.recordServiceAndStartPosa(proposal, for: client, ids: posaIDs, startedAt: startedAt)
                timers.askForNotificationsAfterStart()
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                dismiss()
            } catch {
                saveError = String(localized: "Formula non salvata e posa non avviata. \(error.message)")
                isSaving = false
            }
        }
    }

    private func saveRecipe() {
        guard let proposal else { return }
        do throws(DataError) {
            try formulas.saveRecipe(name: recipeName, formula: proposal.formula)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } catch {
            saveError = error == .invalidData
                ? String(localized: "Dai alla ricetta un nome da 1 a 60 caratteri.")
                : error.message
        }
    }
}

// MARK: - Pezzi della schermata

/// Puntini dei passi: quello attivo è più lungo.
private struct StepDots: View {
    let current: Int
    let count: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? HoroColor.ink : HoroColor.ink.opacity(0.18))
                    .frame(width: index == current ? 22 : 8, height: 8)
            }
        }
        .animation(.spring(duration: 0.3, bounce: 0), value: current)
        .accessibilityElement()
        .accessibilityLabel("Passo \(current + 1) di \(count)")
    }
}

private struct StepTitle: View {
    let text: Text

    init(_ key: LocalizedStringKey) {
        text = Text(key)
    }

    /// Per testi già tradotti, come il titolo della proposta.
    init(verbatim string: String) {
        text = Text(verbatim: string)
    }

    var body: some View {
        text
            .font(HoroFont.pageTitle)
            .tracking(HoroFont.Tracking.pageTitle)
            .foregroundStyle(HoroColor.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Riga cliente con il cerchio di selezione.
private struct ClientPickRow: View {
    let client: Client
    let isSelected: Bool
    let action: () -> Void

    private var detail: String {
        if let health = client.health {
            return String(localized: "Tono \(client.tone) · salute \(health.score)%")
        }
        return String(localized: "Tono \(client.tone)")
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: HoroSpacing.m) {
                ClientAvatar(initials: client.initials, seed: client.id)
                VStack(alignment: .leading, spacing: 2) {
                    Text(client.fullName)
                        .font(HoroFont.listTitle)
                        .foregroundStyle(HoroColor.ink)
                    Text(detail)
                        .font(HoroFont.caption)
                        .foregroundStyle(HoroColor.ink2)
                }
                Spacer(minLength: HoroSpacing.s)
                ZStack {
                    Circle()
                        .strokeBorder(isSelected ? Color.clear : HoroColor.line, lineWidth: 1.5)
                    if isSelected {
                        Circle().fill(HoroColor.ink)
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(HoroColor.onInk)
                    }
                }
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
            }
            .padding(.horizontal, HoroSpacing.l)
            .frame(minHeight: 68)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(client.fullName), \(detail)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Tessera di un tono di arrivo: campione, codice e nome breve.
private struct ToneTile: View {
    let tone: HairTone
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ToneSwatch(code: tone.code, size: 40)
                Text(tone.code)
                    .font(HoroFont.bodyStrong)
                    .monospacedDigit()
                    .foregroundStyle(HoroColor.ink)
                Text(tone.shortName)
                    .font(HoroFont.label.weight(.regular))
                    .foregroundStyle(HoroColor.ink2)
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
                    .minimumScaleFactor(0.85)
            }
            .padding(.vertical, HoroSpacing.m)
            .padding(.horizontal, HoroSpacing.xs)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color.white : Color.clear, in: .rect(cornerRadius: HoroRadius.tile))
            .glassEffect(isSelected ? Glass.identity : Glass.regular.tint(.white.opacity(0.35)).interactive(), in: .rect(cornerRadius: HoroRadius.tile))
            .overlay {
                RoundedRectangle(cornerRadius: HoroRadius.tile)
                    .strokeBorder(isSelected ? HoroColor.ink : .clear, lineWidth: 2)
            }
            .contentShape(.rect(cornerRadius: HoroRadius.tile))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(tone.code), \(tone.name)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Card con i due campioni, da → a, e il nome della cliente.
private struct ProposalHeader: View {
    let proposal: FormulaProposal
    let clientName: String

    var body: some View {
        GlassCard {
            HStack(spacing: HoroSpacing.m) {
                ToneSwatch(code: proposal.baseTone, size: 44)
                Image(systemName: "arrow.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(HoroColor.ink2)
                ToneSwatch(code: proposal.targetTone, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(clientName)
                        .font(HoroFont.listTitle)
                        .foregroundStyle(HoroColor.ink)
                    Text(verbatim: "\(proposal.baseTone) → \(proposal.targetTone)")
                        .font(HoroFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(HoroColor.ink2)
                }
                .padding(.leading, HoroSpacing.xs)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(clientName): da \(proposal.baseTone) a \(proposal.targetTone)")
    }
}

/// Righe della proposta: colori, ossidante, tempo e totale.
private struct ProposalRows: View {
    let proposal: FormulaProposal
    @Binding var colorGrams: Int

    var body: some View {
        let colors = proposal.colors
        VStack(spacing: 0) {
            ForEach(Array(colors.enumerated()), id: \.offset) { index, portion in
                let tone = HairTone.swatch(for: portion.tone)
                let isNaturalBase = portion.tone == proposal.naturalBase
                ProposalRow(
                    title: isNaturalBase
                        ? String(localized: "\(portion.tone) Base naturale")
                        : "\(tone.code) \(tone.name)",
                    detail: isNaturalBase ? String(localized: "Copertura dei bianchi") : String(localized: "Colore"),
                    value: "\(portion.grams) g"
                ) {
                    ToneSwatch(code: portion.tone, size: 32)
                }
                if colors.count == 1 && index == 0 {
                    GramsStepper(grams: $colorGrams).padding(.horizontal, HoroSpacing.l).padding(.bottom, HoroSpacing.m)
                }
                Divider().overlay(HoroColor.fill1).padding(.leading, 64)
            }
            if colors.count > 1 {
                GramsStepper(grams: $colorGrams).padding(.horizontal, HoroSpacing.l).padding(.vertical, HoroSpacing.m)
                Divider().overlay(HoroColor.fill1).padding(.leading, 64)
            }
            ProposalRow(
                title: String(localized: "Ossidante \(proposal.oxidantVol) vol"),
                detail: proposal.oxidantDetail,
                value: "\(proposal.oxidantGrams) g"
            ) {
                RowIcon(systemName: "drop")
            }
            Divider().overlay(HoroColor.fill1).padding(.leading, 64)
            ProposalRow(
                title: String(localized: "Tempo di posa"),
                detail: proposal.minutesDetail,
                value: "\(proposal.minutes) min"
            ) {
                RowIcon(systemName: "timer")
            }
            Divider().overlay(HoroColor.fill1)
            HStack {
                Text("Totale · rapporto 1 : 1,5")
                    .font(HoroFont.bodyStrong)
                    .foregroundStyle(HoroColor.ink)
                Spacer()
                Text(verbatim: "\(proposal.colorGrams + proposal.oxidantGrams) g")
                    .font(HoroFont.zoneValue)
                    .monospacedDigit()
                    .foregroundStyle(HoroColor.ink)
            }
            .padding(.horizontal, HoroSpacing.l)
            .frame(minHeight: 52)
            .accessibilityElement(children: .combine)
        }
        .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))
    }
}

private struct ProposalRow<Leading: View>: View {
    let title: String
    let detail: String
    let value: String
    @ViewBuilder var leading: Leading

    var body: some View {
        HStack(spacing: HoroSpacing.m) {
            leading.frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(HoroFont.listTitle)
                    .foregroundStyle(HoroColor.ink)
                Text(detail)
                    .font(HoroFont.caption)
                    .foregroundStyle(HoroColor.ink2)
            }
            Spacer(minLength: HoroSpacing.s)
            Text(verbatim: value)
                .font(HoroFont.zoneValue)
                .monospacedDigit()
                .foregroundStyle(HoroColor.ink)
        }
        .padding(.horizontal, HoroSpacing.l)
        .frame(minHeight: 64)
        .accessibilityElement(children: .combine)
    }
}

private struct RowIcon: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(HoroColor.ink)
            .frame(width: 32, height: 32)
            .background(HoroColor.fill1, in: .circle)
            .accessibilityHidden(true)
    }
}

/// Grammi di colore, a passi di 5 g.
private struct GramsStepper: View {
    @Binding var grams: Int

    private let range = FormulaProposal.colorGramsRange
    private let step = FormulaProposal.colorGramsStep

    var body: some View {
        HStack(spacing: HoroSpacing.m) {
            Text("Quantità di colore")
                .font(HoroFont.bodySmall)
                .foregroundStyle(HoroColor.ink2)
            Spacer()
            stepButton("Meno colore", systemImage: "minus", enabled: grams > range.lowerBound) {
                grams = max(range.lowerBound, grams - step)
            }
            Text(verbatim: "\(grams) g")
                .font(HoroFont.bodyStrong)
                .monospacedDigit()
                .frame(minWidth: 44)
            stepButton("Più colore", systemImage: "plus", enabled: grams < range.upperBound) {
                grams = min(range.upperBound, grams + step)
            }
        }
        .sensoryFeedback(.selection, trigger: grams)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Quantità di colore")
        .accessibilityValue("\(grams) grammi")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: grams = min(range.upperBound, grams + step)
            case .decrement: grams = max(range.lowerBound, grams - step)
            @unknown default: break
            }
        }
    }

    private func stepButton(_ label: LocalizedStringKey, systemImage: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(label, systemImage: systemImage, action: action)
            .labelStyle(.iconOnly)
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(HoroColor.ink)
            .frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
            .glassEffect(.regular.interactive(), in: .circle)
            .disabled(!enabled)
            .opacity(enabled ? 1 : 0.4)
    }
}

#if DEBUG
#Preview {
    CreateFormulaView(request: FormulaRequest(clientID: "giulia"))
        .environment(ClientsModel.preview())
        .environment(FormulasModel.preview())
}
#endif
