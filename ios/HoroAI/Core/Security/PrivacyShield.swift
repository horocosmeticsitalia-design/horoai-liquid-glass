import SwiftUI

/// Copertura mostrata quando l'app non è in primo piano, così l'anteprima nel multitasking
/// non mostra mai i dati delle clienti (regola 7 di AGENTS.md). La mostra `securityCover`.
struct PrivacyCover: View {
    var body: some View {
        ZStack {
            HaloBackground()
            Text("Horo AI")
                .font(HoroFont.greeting)
                .foregroundStyle(HoroColor.ink)
        }
        .accessibilityHidden(true)
    }
}
