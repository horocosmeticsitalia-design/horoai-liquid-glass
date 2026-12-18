import SwiftUI

/// Profilo › Squadra: chi lavora nel salone. Il titolare crea i codici di invito
/// e toglie le persone; tutto passa dal server, che controlla chi è il titolare.
struct TeamView: View {
    @Environment(AppSession.self) private var session
    @Environment(ClientsModel.self) private var clients
    @State private var members: [TeamMember] = []
    @State private var isLoading = true
    @State private var loadError: TeamError?
    @State private var inviteRole: JobRole = .colorist
    @State private var invite: TeamInvite?
    @State private var isCreating = false
    @State private var inviteError: TeamError?
    @State private var memberToRemove: TeamMember?
    @State private var removeError: TeamError?

    private var myUID: String? { session.user?.uid }
    private var isOwner: Bool { members.contains { $0.id == myUID && $0.isOwner } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HoroSpacing.section) {
                membersSection
                if isOwner {
                    inviteSection
                } else if !isLoading && loadError == nil {
                    Text("Solo il titolare del salone invita o toglie le persone.")
                        .font(HoroFont.caption)
                        .foregroundStyle(HoroColor.ink2)
                        .padding(.horizontal, 6)
                }
            }
            .padding(.horizontal, HoroSpacing.screen)
            .padding(.bottom, HoroSpacing.section)
        }
        .background { HaloBackground() }
        .navigationTitle("Squadra")
        .navigationBarTitleDisplayMode(.large)
        .hidesHoroTabBar()
        .task { await load() }
        .refreshable { await load() }
        .confirmationDialog(
            removeQuestion,
            isPresented: Binding(get: { memberToRemove != nil }, set: { if !$0 { memberToRemove = nil } }),
            titleVisibility: .visible,
            presenting: memberToRemove
        ) { member in
            Button("Togli dalla squadra", role: .destructive) { remove(member) }
            Button("Annulla", role: .cancel) {}
        } message: { _ in
            Text("Non vedrà più le clienti del salone. Le schede e le formule restano al salone.")
        }
        .alert(
            "Persona non tolta",
            isPresented: Binding(get: { removeError != nil }, set: { if !$0 { removeError = nil } }),
            presenting: removeError
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { error in
            Text(error.message)
        }
    }

    // MARK: - Persone

    private var membersSection: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.s) {
            SectionLabel(title: "Nel salone")
            VStack(spacing: 0) {
                if isLoading && members.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .accessibilityLabel("Caricamento della squadra")
                } else if let loadError, members.isEmpty {
                    Text(loadError.message)
                        .font(HoroFont.bodySmall)
                        .foregroundStyle(HoroColor.ink2)
                        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                } else {
                    ForEach(Array(members.enumerated()), id: \.element.id) { index, member in
                        MemberRow(
                            member: member,
                            isMe: member.id == myUID,
                            canRemove: isOwner && !member.isOwner,
                            colorIndex: index
                        ) {
                            memberToRemove = member
                        }
                        .overlay(alignment: .top) {
                            if index > 0 {
                                Rectangle().fill(HoroColor.fill1).frame(height: 1)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, HoroSpacing.l)
            .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))
        }
    }

    private var removeQuestion: String {
        guard let memberToRemove else { return "" }
        return String(localized: "Vuoi togliere \(displayName(memberToRemove)) dalla squadra?")
    }

    // MARK: - Invito

    private var inviteSection: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.s) {
            SectionLabel(title: "Invita una persona")
            GlassCard {
                VStack(alignment: .leading, spacing: HoroSpacing.l) {
                    if let invite {
                        InviteCodeCard(invite: invite, role: inviteRole)
                        Button("Crea un altro codice") {
                            self.invite = nil
                        }
                        .buttonStyle(.horoLink)
                    } else {
                        Text("Crea un codice e mandalo alla persona che vuoi far entrare. Lo inserisce quando configura il suo account.")
                            .font(HoroFont.bodySmall)
                            .foregroundStyle(HoroColor.ink2)
                            .fixedSize(horizontal: false, vertical: true)

                        VStack(alignment: .leading, spacing: HoroSpacing.s) {
                            Text("Entra come")
                                .font(HoroFont.bodyStrong)
                                .foregroundStyle(HoroColor.ink)
                            InviteRolePicker(selection: $inviteRole)
                        }

                        if let inviteError {
                            FormMessage(text: inviteError.message)
                        }

                        Button(action: createInvite) {
                            BusyLabel(title: "Crea codice di invito", isBusy: isCreating)
                        }
                        .buttonStyle(.horoGold)
                        .disabled(isCreating)
                    }
                }
            }
            HoroTip(text: String(localized: "Manda il codice solo a chi vuoi far entrare: chi lo usa vede le schede delle clienti del salone. Vale 48 ore, una volta sola."))
        }
    }

    // MARK: - Azioni

    private func displayName(_ member: TeamMember) -> String {
        if member.id == myUID {
            let mine = session.user?.displayName ?? ""
            return mine.isEmpty ? String(localized: "Tu") : mine
        }
        return member.displayName.isEmpty ? String(localized: member.jobRole.title) : member.displayName
    }

    private func load() async {
        do throws(TeamError) {
            members = try await session.teamMembers()
            loadError = nil
        } catch {
            loadError = error
        }
        isLoading = false
    }

    private func createInvite() {
        guard !isCreating else { return }
        isCreating = true
        inviteError = nil
        Task {
            do throws(TeamError) {
                invite = try await session.createInvite(jobRole: inviteRole)
            } catch {
                inviteError = error
            }
            isCreating = false
        }
    }

    private func remove(_ member: TeamMember) {
        let name = displayName(member)
        Task {
            do throws(TeamError) {
                try await session.removeMember(uid: member.id)
                members.removeAll { $0.id == member.id }
                clients.toast = Toast(text: String(localized: "\(name) non fa più parte della squadra."))
            } catch {
                removeError = error
            }
        }
    }
}

/// Titoletto maiuscolo, come nei gruppi del Profilo.
private struct SectionLabel: View {
    let title: LocalizedStringKey

    var body: some View {
        Text(title)
            .font(HoroFont.label)
            .tracking(HoroFont.Tracking.eyebrow)
            .textCase(.uppercase)
            .foregroundStyle(HoroColor.ink2)
            .padding(.horizontal, 6)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Una persona: iniziale, nome, ruolo; per il titolare, il menu per toglierla.
private struct MemberRow: View {
    let member: TeamMember
    let isMe: Bool
    let canRemove: Bool
    let colorIndex: Int
    let onRemove: () -> Void

    @Environment(AppSession.self) private var session

    var body: some View {
        HStack(spacing: HoroSpacing.m) {
            Text(verbatim: String(name.prefix(1)).uppercased())
                .font(.custom(HoroFont.Sans.semibold, size: 16, relativeTo: .body))
                .foregroundStyle(HoroColor.ink)
                .frame(width: 40, height: 40)
                .background(HoroColor.avatarFills[colorIndex % HoroColor.avatarFills.count], in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: isMe ? String(localized: "\(name) (tu)") : name)
                    .font(HoroFont.input)
                    .foregroundStyle(HoroColor.ink)
                Text(verbatim: roleText)
                    .font(HoroFont.bodySmall)
                    .foregroundStyle(HoroColor.ink2)
            }
            Spacer(minLength: HoroSpacing.s)
            if canRemove {
                Menu {
                    Button("Togli dalla squadra", systemImage: "person.badge.minus", role: .destructive, action: onRemove)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(HoroColor.ink2)
                        .frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
                        .contentShape(.rect)
                }
                .accessibilityLabel(Text("Azioni per \(name)"))
            }
        }
        .frame(minHeight: 64)
        .accessibilityElement(children: canRemove ? .contain : .combine)
    }

    private var name: String {
        if isMe {
            let mine = session.user?.displayName ?? ""
            return mine.isEmpty ? String(localized: "Tu") : mine
        }
        return member.displayName.isEmpty ? String(localized: member.jobRole.title) : member.displayName
    }

    private var roleText: String {
        member.isOwner ? String(localized: "Titolare del salone") : String(localized: member.jobRole.title)
    }
}

/// Colorista o collaboratore: chi entra con un invito non è mai titolare.
private struct InviteRolePicker: View {
    @Binding var selection: JobRole

    var body: some View {
        HStack(spacing: HoroSpacing.xxs) {
            ForEach([JobRole.colorist, JobRole.collaborator], id: \.self) { role in
                let isSelected = role == selection
                Button {
                    selection = role
                } label: {
                    Text(role.title)
                        .font(isSelected ? HoroFont.bodyStrong : HoroFont.bodySmall)
                        .foregroundStyle(isSelected ? HoroColor.onInk : HoroColor.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: HoroSize.touchMin)
                        .background(isSelected ? HoroColor.ink : Color.clear, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(5)
        .glassEffect(.regular.tint(.white.opacity(0.35)), in: .capsule)
    }
}

/// Il codice appena creato, grande e leggibile, con il pulsante per mandarlo.
private struct InviteCodeCard: View {
    let invite: TeamInvite
    let role: JobRole

    var body: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.m) {
            Text("Codice di invito")
                .font(HoroFont.bodyStrong)
                .foregroundStyle(HoroColor.ink)
            Text(verbatim: invite.formattedCode)
                .font(.system(size: 30, weight: .semibold, design: .monospaced))
                .foregroundStyle(HoroColor.ink)
                .textSelection(.enabled)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .accessibilityLabel(Text("Codice \(spelledCode)"))
            Text("Per \(String(localized: role.title).lowercased()). Vale fino a \(invite.expiresAt.formatted(date: .abbreviated, time: .shortened)), una volta sola.")
                .font(HoroFont.caption)
                .foregroundStyle(HoroColor.ink2)
                .fixedSize(horizontal: false, vertical: true)
            ShareLink(item: shareText) {
                Label("Manda il codice", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.horoGold)
        }
    }

    private var shareText: String {
        String(localized: "Entra nel mio salone su Horo AI con il codice \(invite.formattedCode). Vale 48 ore.")
    }

    /// VoiceOver legge il codice carattere per carattere.
    private var spelledCode: String {
        invite.code.map(String.init).joined(separator: " ")
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        TeamView()
    }
    .environment(AppSession.preview())
    .environment(ClientsModel.preview())
    .environment(ChromeState())
}
#endif
