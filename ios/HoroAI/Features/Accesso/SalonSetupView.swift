import SwiftUI

/// A06 · Configura il salone. Crea il salone e ti rende titolare,
/// in un'unica scrittura controllata dalle regole del database.
struct SalonSetupView: View {
    @Environment(AppSession.self) private var session

    @State private var salonName = ""
    @State private var jobRole: JobRole = .owner
    @State private var workMode: WorkMode = .solo
    @State private var isBusy = false
    @State private var showsErrors = false
    @State private var errorMessage: String?
    @State private var isJoinPresented = false

    var body: some View {
        NavigationStack {
            AccessScaffold(
                eyebrow: "Configurazione",
                title: "Il tuo salone",
                subtitle: "Puoi cambiare tutto più avanti, da Profilo."
            ) {
                VStack(alignment: .leading, spacing: HoroSpacing.section) {
                    HoroField(
                        label: "Nome del salone",
                        text: $salonName,
                        kind: .organization,
                        error: showsErrors && !AccountValidation.isValidSalonName(salonName)
                            ? String(localized: "Scrivi il nome del salone.") : nil
                    )

                    VStack(alignment: .leading, spacing: HoroSpacing.s) {
                        Text("Il tuo ruolo")
                            .font(HoroFont.bodyStrong)
                            .foregroundStyle(HoroColor.ink)
                        RoleSelector(selection: $jobRole)
                    }

                    VStack(alignment: .leading, spacing: HoroSpacing.s) {
                        Text("Come lavori")
                            .font(HoroFont.bodyStrong)
                            .foregroundStyle(HoroColor.ink)
                        WorkModeOption(
                            title: "Da sola o da solo",
                            systemImage: "person",
                            isSelected: workMode == .solo
                        ) { workMode = .solo }
                        WorkModeOption(
                            title: "Con una squadra",
                            systemImage: "person.2",
                            isSelected: workMode == .team
                        ) { workMode = .team }
                        Text("Con una squadra puoi passare un servizio a un collega e decidere chi vede che cosa.")
                            .font(HoroFont.caption)
                            .foregroundStyle(HoroColor.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let errorMessage {
                        FormMessage(text: errorMessage)
                    }
                }
            } actions: {
                Button(action: submit) {
                    BusyLabel(title: "Continua", isBusy: isBusy)
                }
                .buttonStyle(.horoGold)
                .disabled(isBusy)
                Button("Hai un codice di invito?") { isJoinPresented = true }
                    .buttonStyle(.horoLink)
                    .disabled(isBusy)
            }
            .sheet(isPresented: $isJoinPresented) {
                JoinSalonView()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Esci") { session.signOut() }
                        .accessibilityLabel("Esci dall'account")
                }
            }
        }
    }

    private func submit() {
        guard !isBusy else { return }
        showsErrors = true
        errorMessage = nil
        guard AccountValidation.isValidSalonName(salonName) else { return }
        isBusy = true
        Task {
            do throws(AccountError) {
                try await session.createSalon(name: salonName, jobRole: jobRole, workMode: workMode)
            } catch {
                errorMessage = error.message
            }
            isBusy = false
        }
    }
}

/// Tre scelte affiancate in una capsula di vetro.
private struct RoleSelector: View {
    @Binding var selection: JobRole

    var body: some View {
        HStack(spacing: HoroSpacing.xxs) {
            ForEach(JobRole.allCases, id: \.self) { role in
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

/// Riquadro selezionabile per "come lavori".
private struct WorkModeOption: View {
    let title: LocalizedStringKey
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: HoroSpacing.m + 2) {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(HoroColor.goldIcon)
                    .frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
                    .accessibilityHidden(true)
                Text(title)
                    .font(HoroFont.rowTitle)
                    .foregroundStyle(HoroColor.ink)
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? HoroColor.goldDeep : HoroColor.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, HoroSpacing.l)
            .padding(.vertical, HoroSpacing.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.tile))
            .overlay {
                RoundedRectangle(cornerRadius: HoroRadius.tile)
                    .strokeBorder(isSelected ? HoroColor.gold : Color.clear, lineWidth: 1.5)
            }
            .contentShape(.rect(cornerRadius: HoroRadius.tile))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#if DEBUG
#Preview {
    SalonSetupView()
        .environment(AppSession.preview())
}
#endif
