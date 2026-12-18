import SwiftUI

/// Entra in un salone con il codice di invito del titolare.
/// Il server controlla il codice: valido 48 ore, una volta sola, al massimo 10 tentativi al giorno.
struct JoinSalonView: View {
    @Environment(AppSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var isBusy = false
    @State private var error: TeamError?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: HoroSpacing.screen) {
                    Text("Chiedi al titolare del salone il codice di invito: lo crea da Profilo › Squadra.")
                        .font(HoroFont.body)
                        .foregroundStyle(HoroColor.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    HoroField(
                        label: "Codice di invito",
                        text: $code,
                        kind: .code,
                        hint: "10 caratteri, per esempio K7MPQ-R2XWZ.",
                        error: error?.message
                    )
                    .onSubmit(join)

                    Button(action: join) {
                        BusyLabel(title: "Entra nel salone", isBusy: isBusy)
                    }
                    .buttonStyle(.horoGold)
                    .disabled(!TeamCode.isComplete(code) || isBusy)
                }
                .padding(.horizontal, HoroSpacing.screen)
                .padding(.vertical, HoroSpacing.l)
            }
            .background { HaloBackground() }
            .navigationTitle("Entra in un salone")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Annulla") { dismiss() }
                        .disabled(isBusy)
                }
            }
            .interactiveDismissDisabled(isBusy)
        }
        .presentationBackground(HoroColor.page)
    }

    private func join() {
        guard TeamCode.isComplete(code), !isBusy else { return }
        isBusy = true
        error = nil
        Task {
            do throws(TeamError) {
                try await session.joinSalon(code: code)
                // La sessione è pronta: l'app apre il salone da sola.
            } catch {
                self.error = error
            }
            isBusy = false
        }
    }
}

#if DEBUG
#Preview {
    JoinSalonView()
        .environment(AppSession.preview())
}
#endif
