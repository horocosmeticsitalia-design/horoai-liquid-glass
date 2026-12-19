import SwiftUI

/// Scheda cliente: chi è, salute del capello, storico e note.
struct ClientDetailView: View {
    let clientID: String

    @Environment(ClientsModel.self) private var model
    @Environment(ChromeState.self) private var chrome
    @Environment(AppSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var isFreeServicePresented = false
    @State private var isDeletePresented = false
    @State private var isDeleting = false
    @State private var deleteError: PrivacyError?
    /// Solo il titolare vede "Elimina cliente": il server comunque lo verifica.
    @State private var isOwner = false
    @State private var history = ServiceHistory()
    /// Visita dello storico aperta nel dettaglio.
    @State private var openVisit: OpenVisit?
    /// Il nome in alto compare solo quando quello grande è uscito dallo schermo.
    @State private var showsBarTitle = false

    private var services: [ServiceRecord] { history.services }
    private var servicesError: DataError? { history.error }
    private var isLoadingServices: Bool { history.isLoading }

    var body: some View {
        Group {
            if let client = model.client(id: clientID) {
                content(client)
                    .navigationTitle(showsBarTitle ? client.fullName : "")
            } else {
                EmptyStateCard(
                    systemImage: "person.crop.circle.badge.questionmark",
                    title: "Scheda non disponibile",
                    message: "La scheda è stata eliminata o non hai più accesso a questo salone."
                )
                .padding(HoroSpacing.screen)
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .background { HaloBackground() }
        .navigationBarTitleDisplayMode(.inline)
        .hidesHoroTabBar()
        .onAppear { history.follow(clientID: clientID, in: model) }
        .task { isOwner = (try? await session.salonProfile())?.isOwner ?? false }
        .onDisappear { history.stop() }
        .sheet(isPresented: $isFreeServicePresented) {
            FreeServiceSheet(clientID: clientID)
                .presentationDetents([.large])
        }
        .sheet(item: $openVisit) { visit in
            VisitDetailSheet(serviceID: visit.id, clientID: clientID, history: history, isOwner: isOwner)
                .presentationDetents([.large])
        }
        .toolbar {
            if let client = model.client(id: clientID) {
                ToolbarItem(placement: .topBarTrailing) {
                    moreMenu(client)
                }
            }
        }
        .confirmationDialog(
            deleteQuestion,
            isPresented: $isDeletePresented,
            titleVisibility: .visible
        ) {
            Button("Elimina per sempre", role: .destructive) { delete() }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Si cancellano scheda, storico delle formule, timer e foto. Non si può annullare: se ti servono, esporta prima i dati.")
        }
        .alert(
            "Scheda non eliminata",
            isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } }),
            presenting: deleteError
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { error in
            Text(error.message)
        }
    }

    private var deleteQuestion: String {
        guard let client = model.client(id: clientID) else { return "" }
        return String(localized: "Vuoi eliminare \(client.fullName)?")
    }

    /// Esporta i dati ed elimina la cliente: le due azioni del GDPR.
    @ViewBuilder
    private func moreMenu(_ client: Client) -> some View {
        if isDeleting {
            ProgressView()
                .accessibilityLabel("Eliminazione in corso")
        } else {
            Menu {
                ShareLink(
                    item: ClientExport(client: client, services: services),
                    preview: SharePreview(Text("Dati di \(client.fullName)"))
                ) {
                    Label("Esporta i dati", systemImage: "square.and.arrow.up")
                }
                .disabled(isLoadingServices)
                if isOwner {
                    Button("Elimina cliente", systemImage: "trash", role: .destructive) {
                        isDeletePresented = true
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(HoroColor.ink)
                    .frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
                    .contentShape(.rect)
            }
            .accessibilityLabel("Altre azioni")
        }
    }

    private func delete() {
        guard let client = model.client(id: clientID) else { return }
        let name = client.firstName
        isDeleting = true
        Task {
            do throws(PrivacyError) {
                try await session.deleteClient(id: clientID)
                isDeleting = false
                model.toast = Toast(text: String(localized: "Scheda di \(name) eliminata."))
                dismiss()
            } catch {
                isDeleting = false
                deleteError = error
            }
        }
    }

    /// Servizio, Formula, Chiedi: le tre azioni della scheda, come nella grafica.
    private func actions(_ client: Client) -> some View {
        HStack(spacing: 10) {
            ClientActionTile(title: "Servizio", systemImage: "timer", style: .glass) {
                isFreeServicePresented = true
            }
            .accessibilityHint("Avvia un timer di posa per \(client.fullName)")
            ClientActionTile(title: "Formula", systemImage: "sparkle", style: .gold) {
                chrome.formulaRequest = FormulaRequest(clientID: client.id)
            }
            .accessibilityHint("Crea una formula per \(client.fullName)")
            ClientActionTile(title: "Chiedi", systemImage: "message", style: .glass) {
                chrome.openAssistant(clientID: client.id)
            }
            .accessibilityHint("Apre Horo AI")
        }
    }

    private func content(_ client: Client) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HoroSpacing.screen + 2) {
                header(client)
                actions(client)
                healthSection(client)
                historySection
                notesSection(client)
            }
            .padding(.horizontal, HoroSpacing.screen)
            .padding(.top, HoroSpacing.m)
            .padding(.bottom, HoroSpacing.section * 2)
        }
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > 170
        } action: { _, isPastName in
            withAnimation(.easeInOut(duration: 0.2)) { showsBarTitle = isPastName }
        }
    }

    private func header(_ client: Client) -> some View {
        VStack(spacing: 6) {
            ClientAvatar(initials: client.initials, seed: client.id, size: 88)
                .padding(.bottom, 6)
            Text(client.fullName)
                .font(HoroFont.pageTitle)
                .tracking(HoroFont.Tracking.pageTitle)
                .foregroundStyle(HoroColor.ink)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(ClientFormat.since(client))
                .font(HoroFont.bodySmall)
                .foregroundStyle(HoroColor.ink2)
                .multilineTextAlignment(.center)
            HStack(spacing: 6) {
                ToneSwatch(code: client.tone, size: 20)
                Text("Tono \(client.tone)")
                    .font(HoroFont.bodyStrong)
                    .foregroundStyle(HoroColor.ink)
            }
            .padding(.top, HoroSpacing.xs)
            .accessibilityElement(children: .combine)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func healthSection(_ client: Client) -> some View {
        Group {
            if let health = client.health {
                HealthSummary(health: health)
            } else {
                VStack(alignment: .leading, spacing: HoroSpacing.m) {
                    Text("Salute del capello")
                        .font(HoroFont.cardTitle)
                        .foregroundStyle(HoroColor.ink)
                        .accessibilityAddTraits(.isHeader)
                    HoroTip(text: String(localized: "Ancora nessun dato sul capello: la prima analisi arriva con il primo servizio."))
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.card))
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.m) {
            SectionTitle("Storico")
            VStack(spacing: 0) {
                if isLoadingServices {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, HoroSpacing.l)
                } else if let servicesError, services.isEmpty {
                    Text(servicesError.message)
                        .font(HoroFont.bodySmall)
                        .foregroundStyle(HoroColor.ink2)
                        .padding(.vertical, HoroSpacing.l)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else if services.isEmpty {
                    Text("Nessun servizio registrato. Lo storico si riempie con le formule e le pose.")
                        .font(HoroFont.bodySmall)
                        .foregroundStyle(HoroColor.ink2)
                        .padding(.vertical, HoroSpacing.l)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(Array(services.enumerated()), id: \.element.id) { index, service in
                        Button {
                            openVisit = OpenVisit(id: service.id)
                        } label: {
                            ServiceRow(service: service)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Apre il dettaglio della visita")
                        .overlay(alignment: .top) {
                            if index > 0 {
                                Rectangle().fill(HoroColor.fill1).frame(height: 1)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, HoroSpacing.l)
            .padding(.vertical, HoroSpacing.xs)
            .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))
        }
    }

    private func notesSection(_ client: Client) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Note e preferenze")
                .font(HoroFont.cardTitle)
                .foregroundStyle(HoroColor.ink)
                .accessibilityAddTraits(.isHeader)
            Text(client.notes ?? String(localized: "Nessuna nota."))
                .font(HoroFont.bodySmall)
                .foregroundStyle(HoroColor.ink2)
                .fixedSize(horizontal: false, vertical: true)
            if let phone = client.phone, let url = URL(string: "tel:\(phone.filter { !$0.isWhitespace })") {
                Link(destination: url) {
                    Label(phone, systemImage: "phone")
                        .font(HoroFont.bodyStrong)
                        .foregroundStyle(HoroColor.goldText)
                        .frame(minHeight: HoroSize.touchMin)
                }
                .accessibilityLabel("Chiama \(phone)")
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.card))
    }
}

/// Storico dei servizi della scheda aperta, aggiornato dal database.
@Observable
final class ServiceHistory {
    private(set) var services: [ServiceRecord] = []
    private(set) var error: DataError?
    private(set) var isLoading = true
    @ObservationIgnored private var token: (any ListenerToken)?

    func follow(clientID: String, in model: ClientsModel) {
        guard token == nil else { return }
        token = model.store.observeServices(clientID: clientID, salonID: model.salonID) { [weak self] result in
            guard let self else { return }
            isLoading = false
            switch result {
            case .success(let records):
                services = records
                error = nil
            case .failure(let failure):
                error = failure
            }
        }
    }

    func stop() {
        token?.cancel()
        token = nil
    }
}

/// Riquadro d'azione della scheda: icona sopra, parola sotto.
private struct ClientActionTile: View {
    enum Style {
        case glass
        case gold
    }

    let title: LocalizedStringKey
    let systemImage: String
    let style: Style
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: systemImage)
                    // Icone nere e sottili su tutti e tre i riquadri, come nella grafica.
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(HoroColor.ink)
                    .accessibilityHidden(true)
                Text(title)
                    .font(HoroFont.bodyStrong)
                    .foregroundStyle(HoroColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: 72)
            .contentShape(.rect(cornerRadius: HoroRadius.tile))
        }
        .buttonStyle(.plain)
        .background {
            if style == .gold {
                RoundedRectangle(cornerRadius: HoroRadius.tile).fill(HoroColor.goldMetal)
            }
        }
        .glassEffect(style == .gold ? .identity : .regular.tint(.white.opacity(0.35)).interactive(), in: .rect(cornerRadius: HoroRadius.tile))
    }
}

/// Una visita aperta nel dettaglio.
private struct OpenVisit: Identifiable {
    let id: String
}

/// Una riga dello storico: tono, servizio, formula, stato della formula usata, data.
/// Si tocca per aprire il dettaglio della visita.
private struct ServiceRow: View {
    let service: ServiceRecord

    var body: some View {
        HStack(spacing: HoroSpacing.m) {
            ToneSwatch(code: service.colors.first ?? "", size: 28)
            VStack(alignment: .leading, spacing: HoroSpacing.xxs) {
                Text(service.type.title)
                    .font(HoroFont.listTitle)
                    .foregroundStyle(HoroColor.ink)
                Text(service.historySummary)
                    .font(HoroFont.bodySmall)
                    .monospacedDigit()
                    .foregroundStyle(HoroColor.ink2)
                ApplicationStatusPill(status: service.applicationStatus, isCompact: true)
                    .padding(.top, HoroSpacing.xxs)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(service.date, format: .dateTime.day().month(.abbreviated))
                .font(HoroFont.caption)
                .foregroundStyle(HoroColor.ink2)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(HoroColor.ink3)
                .accessibilityHidden(true)
        }
        .padding(.vertical, HoroSpacing.m)
        .frame(minHeight: HoroSize.touchMin)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        ClientDetailView(clientID: "giulia")
    }
    .environment(ClientsModel.preview())
    .environment(TimersModel.preview())
    .environment(ChromeState())
    .environment(AppSession.preview())
}
#endif
