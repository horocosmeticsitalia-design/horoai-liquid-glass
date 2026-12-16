import SwiftUI

struct ClientsView: View {
    var body: some View {
        ScreenScaffold(title: "Clienti") {
            EmptyStateCard(
                systemImage: "person.crop.rectangle.stack",
                title: "Le tue clienti",
                message: "Qui trovi le schede delle clienti: tono, salute del capello e formule."
            )
        }
    }
}

#Preview {
    ClientsView()
}
