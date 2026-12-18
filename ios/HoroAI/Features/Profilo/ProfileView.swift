import SwiftUI

/// Profilo: chi sei, il tuo salone, Horo AI, accessibilità e account, come nella grafica.
/// Mostra solo ciò che l'app sa davvero: niente voci finte.
struct ProfileView: View {
    @Environment(AppSession.self) private var session
    @Environment(FormulasModel.self) private var formulas
    @Environment(AppLock.self) private var lock
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var salon: SalonProfile?
    @State private var loadError: AccountError?
    @State private var isLearnPresented = false
    @State private var isSignOutPresented = false
    @State private var isDeleteAccountPresented = false
    @State private var teamCount: Int?

    var body: some View {
        ScreenScaffold(title: "Profilo") {
            header

            if let loadError, salon == nil {
                Text(loadError.message)
                    .font(HoroFont.bodySmall)
                    .foregroundStyle(HoroColor.ink2)
            }

            SettingsGroup(title: "Salone") {
                SettingsRow(title: "Nome", value: salon?.name ?? "–")
                SettingsRow(title: "Come lavori", value: workModeText)
                SettingsLinkRow(title: "Squadra", value: teamText) { TeamView() }
            }

            SettingsGroup(title: "Horo AI") {
                SettingsButtonRow(title: "Stile appreso", value: "\(min(formulas.recipes.count, TodaySummary.recipesToLearn))/\(TodaySummary.recipesToLearn)") {
                    isLearnPresented = true
                }
                SettingsRow(title: "Lingua delle risposte", value: String(localized: "Italiano"))
            }

            SettingsGroup(
                title: "Aspetto e accessibilità",
                footer: "Horo AI segue le impostazioni dell'iPhone: le cambi in Impostazioni › Accessibilità."
            ) {
                SettingsRow(title: "Riduci movimento", value: onOff(reduceMotion))
                SettingsRow(title: "Riduci trasparenza", value: onOff(reduceTransparency))
            }

            SettingsGroup(
                title: "Account",
                footer: "All'apertura e dopo un minuto fuori dall'app, Horo AI chiede lo sblocco per proteggere le schede delle clienti."
            ) {
                SettingsRow(title: "Email", value: session.user?.email ?? "–")
                SettingsRow(title: "Blocco dell'app", value: lock.summary)
                SettingsLinkRow(title: "Privacy e dati") { PrivacyView() }
                SettingsButtonRow(title: "Esci", value: nil, tint: HoroColor.statusBadText, showsChevron: false) {
                    isSignOutPresented = true
                }
                SettingsButtonRow(title: "Elimina account", value: nil, tint: HoroColor.statusBadText) {
                    isDeleteAccountPresented = true
                }
            }

            Text(verbatim: "Horo AI \(Self.version)")
                .font(HoroFont.caption)
                .foregroundStyle(HoroColor.ink2)
                .frame(maxWidth: .infinity)
        }
        .task { await load() }
        .sheet(isPresented: $isDeleteAccountPresented) {
            DeleteAccountView(salon: salon)
        }
        .sheet(isPresented: $isLearnPresented) {
            LearnSheet(recipesCount: formulas.recipes.count)
                .presentationDetents([.medium])
        }
        .confirmationDialog("Vuoi uscire dall'account?", isPresented: $isSignOutPresented, titleVisibility: .visible) {
            Button("Esci", role: .destructive) { session.signOut() }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text(session.user?.signsInWithApple == true
                ? "I dati restano al sicuro nel salone. Per rientrare usa Continua con Apple."
                : "I dati restano al sicuro nel salone. Per rientrare ti servono email e password.")
        }
    }

    private var header: some View {
        let name = displayName
        return HStack(spacing: 14) {
            Text(verbatim: String(name.prefix(1)).uppercased())
                .font(.custom(HoroFont.Sans.semibold, size: 22, relativeTo: .title2))
                .foregroundStyle(HoroColor.ink)
                .frame(width: 60, height: 60)
                .background(HoroColor.avatarFills[0], in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: name)
                    .font(HoroFont.sectionTitle)
                    .tracking(HoroFont.Tracking.sectionTitle)
                    .foregroundStyle(HoroColor.ink)
                Text(verbatim: roleText)
                    .font(HoroFont.bodySmall)
                    .foregroundStyle(HoroColor.ink2)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.card))
        .accessibilityElement(children: .combine)
    }

    private var displayName: String {
        guard let user = session.user else { return "–" }
        return user.displayName.isEmpty ? user.email : user.displayName
    }

    private var roleText: String {
        guard let salon else { return " " }
        let role = String(localized: salon.jobRole.title)
        if salon.isOwner && salon.jobRole != .owner {
            return String(localized: "\(role) · titolare del salone")
        }
        return role
    }

    private var workModeText: String {
        switch salon?.workMode {
        case .solo: String(localized: "Da sola o da solo")
        case .team: String(localized: "In squadra")
        case nil: "–"
        }
    }

    private var teamText: String {
        switch teamCount {
        case nil: "–"
        case 1: String(localized: "Solo tu")
        case let count?: String(localized: "\(count) persone")
        }
    }

    private func onOff(_ value: Bool) -> String {
        value ? String(localized: "Attivo") : String(localized: "Spento")
    }

    private func load() async {
        do throws(AccountError) {
            salon = try await session.salonProfile()
            loadError = nil
            teamCount = (try? await session.teamMembers())?.count
        } catch {
            loadError = error
        }
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}

/// Gruppo di impostazioni: titoletto maiuscolo e righe in vetro.
private struct SettingsGroup<Content: View>: View {
    let title: LocalizedStringKey
    var footer: LocalizedStringKey?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.s) {
            Text(title)
                .font(HoroFont.label)
                .tracking(HoroFont.Tracking.eyebrow)
                .textCase(.uppercase)
                .foregroundStyle(HoroColor.ink2)
                .padding(.horizontal, 6)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        row.overlay(alignment: .top) {
                            if index > 0 {
                                Rectangle().fill(HoroColor.fill1).frame(height: 1)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, HoroSpacing.l)
            .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))
            if let footer {
                Text(footer)
                    .font(HoroFont.caption)
                    .foregroundStyle(HoroColor.ink2)
                    .padding(.horizontal, 6)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Riga di sola lettura: voce e valore.
private struct SettingsRow: View {
    let title: LocalizedStringKey
    let value: String

    var body: some View {
        HStack(spacing: HoroSpacing.m) {
            Text(title)
                .font(HoroFont.input)
                .foregroundStyle(HoroColor.ink)
            Spacer(minLength: HoroSpacing.s)
            Text(verbatim: value)
                .font(HoroFont.bodySmall)
                .foregroundStyle(HoroColor.ink2)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
        }
        .frame(minHeight: 56)
        .accessibilityElement(children: .combine)
    }
}

/// Riga che fa qualcosa: apre un foglio o esce.
private struct SettingsButtonRow: View {
    let title: LocalizedStringKey
    let value: String?
    var tint: Color = HoroColor.ink
    var showsChevron = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: HoroSpacing.m) {
                Text(title)
                    .font(HoroFont.input)
                    .foregroundStyle(tint)
                Spacer(minLength: HoroSpacing.s)
                if let value {
                    Text(verbatim: value)
                        .font(HoroFont.bodySmall)
                        .monospacedDigit()
                        .foregroundStyle(HoroColor.ink2)
                }
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(HoroColor.ink3)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: 56)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// Riga che apre una pagina.
private struct SettingsLinkRow<Destination: View>: View {
    let title: LocalizedStringKey
    var value: String?
    @ViewBuilder var destination: Destination

    var body: some View {
        NavigationLink {
            destination
        } label: {
            HStack {
                Text(title)
                    .font(HoroFont.input)
                    .foregroundStyle(HoroColor.ink)
                Spacer(minLength: HoroSpacing.s)
                if let value {
                    Text(verbatim: value)
                        .font(HoroFont.bodySmall)
                        .foregroundStyle(HoroColor.ink2)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(HoroColor.ink3)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 56)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// "Stile appreso": cosa sa Horo AI del tuo modo di lavorare.
private struct LearnSheet: View {
    let recipesCount: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: HoroSpacing.l) {
                LearnCard(recipesCount: recipesCount)
                Text("Horo AI usa le ricette che salvi come punto di partenza per le proposte. Restano nel tuo salone e non vengono condivise con altri saloni.")
                    .font(HoroFont.bodySmall)
                    .foregroundStyle(HoroColor.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
            }
            .padding(HoroSpacing.screen)
            .background(HoroColor.page)
            .navigationTitle("Stile appreso")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Chiudi", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .presentationBackground(HoroColor.page)
    }
}

/// "Privacy e dati": dove stanno i dati, chi li vede, cosa va all'AI.
struct PrivacyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PrivacyCard(
                    systemImage: "building.columns",
                    title: "Dove stanno i dati",
                    message: "Nell'Unione Europea, nei server di Google in Belgio. Il collegamento è sempre cifrato."
                )
                PrivacyCard(
                    systemImage: "person.2",
                    title: "Chi li vede",
                    message: "Solo chi fa parte del tuo salone. Le regole del server bloccano tutti gli altri, anche chi conosce l'app."
                )
                PrivacyCard(
                    systemImage: "sparkles",
                    title: "Cosa arriva a Horo AI",
                    message: "Solo dati tecnici: toni, percentuali, servizio. Mai nome, telefono, foto o note delle clienti."
                )
                PrivacyCard(
                    systemImage: "square.and.arrow.up",
                    title: "Esportare e cancellare",
                    message: "Esporti o elimini una cliente dalla sua scheda, con il pulsante in alto a destra. Il tuo account lo elimini da Profilo › Elimina account."
                )
            }
            .padding(.horizontal, HoroSpacing.screen)
            .padding(.bottom, HoroSpacing.section)
        }
        .background { HaloBackground() }
        .navigationTitle("Privacy e dati")
        .navigationBarTitleDisplayMode(.large)
        .hidesHoroTabBar()
    }
}

private struct PrivacyCard: View {
    let systemImage: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey

    var body: some View {
        GlassCard {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: systemImage)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(HoroColor.goldIcon)
                    .frame(width: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(HoroFont.cardTitle)
                        .foregroundStyle(HoroColor.ink)
                    Text(message)
                        .font(HoroFont.bodySmall)
                        .foregroundStyle(HoroColor.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview {
    ProfileView()
        .environment(AppSession.preview())
        .environment(FormulasModel.preview())
        .environment(ClientsModel.preview())
        .environment(ChromeState())
        .environment(AppLock(authenticator: FakeDeviceAuthenticator(), startsLocked: false))
}
#endif
