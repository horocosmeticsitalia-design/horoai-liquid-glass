import SwiftUI

/// Horo AI si apre sopra la schermata corrente, dal pulsante con la scintilla.
struct AssistantView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScreenScaffold(title: "Horo AI") {
            EmptyStateCard(
                systemImage: "sparkles",
                title: "Il tuo assistente colore",
                message: "Chiedi una formula partendo da tono di base e tono desiderato. Horo AI riceve solo dati tecnici, mai nomi o foto."
            )
        } toolbar: {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Chiudi", systemImage: "xmark") {
                    dismiss()
                }
                .accessibilityLabel("Chiudi Horo AI")
            }
        }
    }
}

#Preview {
    AssistantView()
}
