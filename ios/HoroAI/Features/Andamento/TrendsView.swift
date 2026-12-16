import SwiftUI

struct TrendsView: View {
    var body: some View {
        ScreenScaffold(title: "Andamento") {
            EmptyStateCard(
                systemImage: "chart.line.uptrend.xyaxis",
                title: "Il tuo andamento",
                message: "Servizi della settimana e salute media del capello delle tue clienti."
            )
        }
    }
}

#Preview {
    TrendsView()
}
