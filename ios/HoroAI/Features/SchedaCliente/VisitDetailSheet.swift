import SwiftUI

/// Dettaglio di una visita dello storico: la formula prevista (A1), com'è stata applicata,
/// chi l'ha registrata e quando. Da qui si conferma la formula prevista o si registra
/// la variante (A2). La formula prevista non cambia mai: la variante si aggiunge accanto.
struct VisitDetailSheet: View {
    let serviceID: String
    let clientID: String
    let history: ServiceHistory
    let isOwner: Bool

    @Environment(ClientsModel.self) private var model
    @Environment(AppSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    /// Nomi della squadra, per "Confermata da Marta". Senza rete resta "una persona del salone".
    @State private var names: [String: String] = [:]
    @State private var isEditing = false
    @State private var isConfirmingPlanned = false
    @State private var isSaving = false
    @State private var feedback: VisitFeedback?
    @State private var savedCount = 0

    /// La visita com'è adesso nello storico: cambia da sola dopo ogni registrazione.
    private var service: ServiceRecord? {
        history.services.first { $0.id == serviceID }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let service {
                    content(service)
                } else {
                    EmptyStateCard(
                        systemImage: "clock.arrow.circlepath",
                        title: "Visita non disponibile",
                        message: "Non è più nello storico di questa scheda."
                    )
                    .padding(HoroSpacing.screen)
                    .frame(maxHeight: .infinity, alignment: .top)
                }
            }
            .background(HoroColor.page)
            .navigationTitle("Visita")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Chiudi", systemImage: "xmark") { dismiss() }
                }
            }
            .navigationDestination(isPresented: $isEditing) {
                if let service, let planned = service.plannedFormula {
                    VariantEditorView(
                        service: service,
                        planned: planned,
                        clientID: clientID,
                        history: history,
                        isOwner: isOwner
                    ) { change, outcome in
                        feedback = VisitFeedback(change: change, outcome: outcome)
                        savedCount += 1
                        isEditing = false
                    }
                }
            }
        }
        .presentationBackground(HoroColor.page)
        .sensoryFeedback(.success, trigger: savedCount)
        .task { await loadNames() }
    }

    private func content(_ service: ServiceRecord) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HoroSpacing.screen) {
                header(service)
                plannedCard(service)
                applicationCard(service)
                if let feedback {
                    FormMessage(text: feedback.text, tone: feedback.tone)
                }
                if service.outcome != nil || service.notes != nil {
                    outcomeCard(service)
                }
            }
            .padding(.horizontal, HoroSpacing.screen)
            .padding(.top, HoroSpacing.s)
            .padding(.bottom, HoroSpacing.section)
        }
    }

    // MARK: Parti della schermata

    private func header(_ service: ServiceRecord) -> some View {
        VStack(alignment: .leading, spacing: HoroSpacing.s) {
            Text(service.type.title)
                .font(HoroFont.sectionTitle)
                .tracking(HoroFont.Tracking.sectionTitle)
                .foregroundStyle(HoroColor.ink)
                .accessibilityAddTraits(.isHeader)
            Text(service.date, format: .dateTime.day().month(.wide).year().hour().minute())
                .font(HoroFont.bodySmall)
                .foregroundStyle(HoroColor.ink2)
            ApplicationStatusPill(status: service.applicationStatus)
                .padding(.top, HoroSpacing.xs)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A1: la formula preparata prima del lavoro, sempre com'era.
    private func plannedCard(_ service: ServiceRecord) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: HoroSpacing.xs) {
                cardTitle(String(localized: "Formula prevista"))
                ForEach(Array(service.colors.enumerated()), id: \.offset) { index, tone in
                    FormulaLine(title: tone, grams: index < service.colorGrams.count ? service.colorGrams[index] : nil) {
                        ToneSwatch(code: tone, size: 28)
                    }
                }
                FormulaLine(title: String(localized: "Ossidante \(service.oxidantVol) vol"), grams: service.oxidantGrams) {
                    LineIcon(systemName: "drop")
                }
                FormulaLine(title: String(localized: "Tempo di posa"), minutes: service.minutes) {
                    LineIcon(systemName: "timer")
                }
                if service.plannedFormula == nil {
                    note(String(localized: "Registrata senza i grammi: le quantità previste non ci sono."))
                }
                if let author = service.createdBy {
                    note(String(localized: "Preparata da \(personName(author))"))
                }
            }
        }
    }

    /// Com'è stata applicata: da confermare, applicata, modificata o da completare.
    private func applicationCard(_ service: ServiceRecord) -> some View {
        let canRecord = model.canRecordApplication(on: service, isOwner: isOwner)
        return GlassCard {
            VStack(alignment: .leading, spacing: HoroSpacing.m) {
                switch service.applicationStatus {
                case .notConfirmed:
                    if service.plannedFormula == nil {
                        cardTitle(ApplicationStatus.notConfirmed.title)
                        bodyText(String(localized: "Questa visita è stata registrata senza i grammi della formula prevista: resta non confermata e non si aggiunge una variante."))
                    } else {
                        cardTitle(String(localized: "Quale formula hai usato?"))
                        bodyText(String(localized: "Nessuno l'ha ancora confermato. La formula prevista resta salvata com'era."))
                        if canRecord {
                            actionButtons(
                                primary: confirmPlannedButton(service),
                                secondary: Button("Registra una variante", action: openEditor)
                            )
                        }
                    }
                case .applied:
                    cardTitle(ApplicationStatus.applied.title)
                    bodyText(String(localized: "Usata la formula prevista, senza modifiche."))
                    stamps(service)
                case .modified:
                    cardTitle(ApplicationStatus.modified.title)
                    variationLines(service)
                    reasonText(service.application?.reason)
                    stamps(service)
                case .toComplete:
                    cardTitle(ApplicationStatus.toComplete.title)
                    variationLines(service)
                    reasonText(service.application?.reason)
                    stamps(service)
                    if canRecord {
                        actionButtons(
                            primary: Button("Completa la variazione", action: openEditor),
                            secondary: confirmPlannedButton(service)
                        )
                    } else {
                        HoroTip(text: String(localized: "Può completarla \(personName(service.application?.draftBy)) o il titolare del salone."))
                    }
                }
            }
        }
    }

    private func outcomeCard(_ service: ServiceRecord) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: HoroSpacing.s) {
                cardTitle(String(localized: "Esito e note"))
                if let outcome = service.outcome {
                    labeledText(String(localized: "Esito"), outcome)
                }
                if let notes = service.notes {
                    labeledText(String(localized: "Note"), notes)
                }
            }
        }
    }

    /// Le quantità della variante, ognuna con la differenza dalla prevista.
    @ViewBuilder
    private func variationLines(_ service: ServiceRecord) -> some View {
        if let variation = service.variation {
            VStack(alignment: .leading, spacing: HoroSpacing.xs) {
                ForEach(variation.components) { component in
                    FormulaLine(title: component.name, grams: component.applied, difference: component.difference) {
                        switch component.kind {
                        case .color(_, let tone): ToneSwatch(code: tone, size: 28)
                        case .oxidant: LineIcon(systemName: "drop")
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func reasonText(_ reason: String?) -> some View {
        if let reason {
            labeledText(String(localized: "Motivo"), reason)
        } else {
            note(String(localized: "Manca il motivo della variazione."))
        }
    }

    /// Chi ha salvato la variazione, chi l'ha confermata e quando: ore del server, mai retrodatate.
    @ViewBuilder
    private func stamps(_ service: ServiceRecord) -> some View {
        if let application = service.application {
            VStack(alignment: .leading, spacing: HoroSpacing.xs) {
                if let draftBy = application.draftBy {
                    stampLine(String(localized: "Variazione salvata da \(personName(draftBy))"), date: application.draftAt)
                }
                if application.kind != .draft {
                    stampLine(String(localized: "Confermata da \(personName(application.appliedBy))"), date: application.appliedAt)
                    if service.isConfirmedAfterVisit() {
                        note(String(localized: "Registrata dopo il giorno della visita."))
                    }
                }
            }
        }
    }

    private func actionButtons(primary: some View, secondary: some View) -> some View {
        VStack(spacing: HoroSpacing.s) {
            primary
                .buttonStyle(.horoGold)
            secondary
                .buttonStyle(.horoGlass)
        }
        .disabled(isSaving)
        .opacity(isSaving ? 0.5 : 1)
        .padding(.top, HoroSpacing.xs)
    }

    /// «Applicata come prevista»: la domanda di conferma esce dal pulsante che l'ha aperta.
    private func confirmPlannedButton(_ service: ServiceRecord) -> some View {
        Button("Applicata come prevista") { isConfirmingPlanned = true }
            .confirmationDialog(
                "Confermi che hai usato la formula prevista?",
                isPresented: $isConfirmingPlanned,
                titleVisibility: .visible
            ) {
                Button("Sì, applicata come prevista") { record(.unchanged) }
                Button("Annulla", role: .cancel) {}
            } message: {
                if service.application?.kind == .draft {
                    Text("La variazione da completare non verrà registrata. La conferma va a tuo nome, con l'ora di adesso, e dopo non si cambia più.")
                } else {
                    Text("La conferma va a tuo nome, con l'ora di adesso, e dopo non si cambia più.")
                }
            }
    }

    private func cardTitle(_ text: String) -> some View {
        Text(text)
            .font(HoroFont.cardTitle)
            .foregroundStyle(HoroColor.ink)
            .accessibilityAddTraits(.isHeader)
    }

    private func bodyText(_ text: String) -> some View {
        Text(text)
            .font(HoroFont.bodySmall)
            .foregroundStyle(HoroColor.ink2)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(HoroFont.caption)
            .foregroundStyle(HoroColor.ink2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, HoroSpacing.xs)
    }

    private func labeledText(_ label: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: HoroSpacing.xxs) {
            Text(label)
                .font(HoroFont.label)
                .foregroundStyle(HoroColor.ink2)
            Text(text)
                .font(HoroFont.bodySmall)
                .foregroundStyle(HoroColor.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func stampLine(_ text: String, date: Date?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: HoroSpacing.xs + 2) {
            Image(systemName: "person.crop.circle")
                .foregroundStyle(HoroColor.ink3)
                .accessibilityHidden(true)
            Text(date.map { "\(text) · \($0.formatted(.dateTime.day().month(.abbreviated).hour().minute()))" } ?? text)
                .foregroundStyle(HoroColor.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(HoroFont.caption)
        .accessibilityElement(children: .combine)
    }

    // MARK: Azioni

    private func openEditor() {
        feedback = nil
        isEditing = true
    }

    /// Conferma la formula prevista così com'era. Un secondo tocco non parte finché il primo non finisce.
    private func record(_ change: ApplicationChange) {
        guard !isSaving, let service else { return }
        isSaving = true
        feedback = nil
        Task {
            do throws(DataError) {
                let outcome = try await model.recordApplication(change, on: service, clientID: clientID, isOwner: isOwner)
                feedback = VisitFeedback(change: change, outcome: outcome)
                savedCount += 1
            } catch {
                feedback = VisitFeedback(error: error)
            }
            isSaving = false
        }
    }

    private func loadNames() async {
        guard let members = try? await session.teamMembers() else { return }
        names = Dictionary(members.map { ($0.id, $0.displayName) }, uniquingKeysWith: { first, _ in first })
    }

    /// "te", il nome nella squadra, oppure "una persona del salone" se non si conosce.
    private func personName(_ id: String?) -> String {
        guard let id else { return String(localized: "una persona del salone") }
        if model.isCurrentUser(id) { return String(localized: "te") }
        if let name = names[id], !name.isEmpty { return name }
        return String(localized: "una persona del salone")
    }
}

/// Com'è andata una registrazione, detto sotto la formula usata.
struct VisitFeedback: Equatable {
    let text: String
    let tone: FormMessage.Tone

    init(change: ApplicationChange, outcome: ApplicationSaveOutcome) {
        tone = .info
        switch (outcome, change) {
        case (.pending, _):
            text = String(localized: "Salvata sul telefono: entra nello storico del salone appena c'è connessione.")
        case (.saved, .unchanged):
            text = String(localized: "Registrata: formula applicata come prevista.")
        case (.saved, .modified):
            text = String(localized: "Registrata: formula modificata.")
        case (.saved, .draft):
            text = String(localized: "Variazione salvata. Completala quando hai il motivo.")
        }
    }

    init(error: DataError) {
        tone = .error
        text = error == .permissionDenied
            ? String(localized: "Non registrata: la visita risulta già confermata oppure non hai il permesso. Controlla lo stato qui sopra.")
            : error.message
    }
}

/// Una riga della formula: icona o tono, nome, grammi o minuti, differenza dalla prevista.
private struct FormulaLine<Leading: View>: View {
    let title: String
    var grams: Int?
    var minutes: Int?
    /// Differenza in grammi dalla formula prevista, per le righe della variante.
    var difference: Int?
    @ViewBuilder var leading: Leading
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Con i caratteri molto grandi la differenza va sotto il nome, che così non si spezza.
        let differenceBelow = dynamicTypeSize.isAccessibilitySize
        HStack(spacing: HoroSpacing.m) {
            leading.frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(HoroFont.listTitle)
                    .foregroundStyle(HoroColor.ink)
                if differenceBelow, let differenceText {
                    differenceLabel(differenceText)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !differenceBelow, let differenceText {
                differenceLabel(differenceText)
            }
            if let value {
                Text(verbatim: value)
                    .font(HoroFont.zoneValue)
                    .monospacedDigit()
                    .foregroundStyle(HoroColor.ink)
            }
        }
        .frame(minHeight: HoroSize.touchMin)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(spokenValue)
    }

    private var differenceText: String? {
        guard let difference, difference != 0 else { return nil }
        return FormulaVariation.signedGrams(difference)
    }

    private func differenceLabel(_ text: String) -> some View {
        Text(verbatim: text)
            .font(HoroFont.bodyStrong)
            .monospacedDigit()
            .foregroundStyle(HoroColor.goldText)
    }

    private var value: String? {
        if let grams { return "\(grams) g" }
        if let minutes { return "\(minutes) min" }
        return nil
    }

    private var spokenValue: String {
        var parts: [String] = []
        if let grams { parts.append(String(localized: "\(grams) grammi")) }
        if let minutes { parts.append(String(localized: "\(minutes) minuti")) }
        if let difference { parts.append(FormulaVariation.spokenDifference(difference)) }
        return parts.joined(separator: ", ")
    }
}

/// Icona tonda accanto a ossidante e tempo, come nella proposta della formula.
struct LineIcon: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(HoroColor.ink)
            .frame(width: 28, height: 28)
            .background(HoroColor.fill1, in: .circle)
            .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview {
    let model = ClientsModel.preview()
    let history = ServiceHistory()
    history.follow(clientID: "elena", in: model)
    return VisitDetailSheet(serviceID: "s6", clientID: "elena", history: history, isOwner: true)
        .environment(model)
        .environment(AppSession.preview())
}
#endif
