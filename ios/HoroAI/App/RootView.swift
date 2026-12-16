import SwiftUI

/// Barra delle tab di sistema: in iOS 26 è già in Liquid Glass.
/// Horo AI usa il ruolo `.search`, così iOS lo mostra come pulsante rotondo separato.
struct RootView: View {
    @State private var selection: AppTab = .today

    var body: some View {
        TabView(selection: $selection) {
            Tab("Oggi", systemImage: "sun.max", value: AppTab.today) {
                TodayView()
            }
            Tab("Clienti", systemImage: "person.2", value: AppTab.clients) {
                ClientsView()
            }
            Tab("Andamento", systemImage: "chart.line.uptrend.xyaxis", value: AppTab.trends) {
                TrendsView()
            }
            Tab("Profilo", systemImage: "person.crop.circle", value: AppTab.profile) {
                ProfileView()
            }
            Tab("Horo AI", systemImage: "sparkles", value: AppTab.assistant, role: .search) {
                AssistantView()
            }
        }
        .tint(HoroColor.ink)
    }
}

#Preview {
    RootView()
}
