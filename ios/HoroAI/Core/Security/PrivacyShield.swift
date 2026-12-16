import SwiftUI

/// Copre l'app quando non è in primo piano, così l'anteprima nel multitasking
/// non mostra mai i dati delle clienti (regola 7 di AGENTS.md).
struct PrivacyShield: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content.overlay {
            if scenePhase != .active {
                PrivacyCover()
            }
        }
    }
}

private struct PrivacyCover: View {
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

extension View {
    func privacyShield() -> some View {
        modifier(PrivacyShield())
    }
}
