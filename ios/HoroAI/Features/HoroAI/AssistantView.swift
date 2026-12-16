import SwiftUI

struct AssistantView: View {
    var body: some View {
        ScreenScaffold(title: "Horo AI") {
            EmptyStateCard(
                systemImage: "sparkles",
                title: "Il tuo assistente colore",
                message: "Chiedi una formula partendo da tono di base e tono desiderato. Horo AI riceve solo dati tecnici, mai nomi o foto."
            )
        }
    }
}

#Preview {
    AssistantView()
}
