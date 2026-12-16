import SwiftUI

/// Schermata principale: le quattro sezioni, la barra in vetro
/// e il pulsante rotondo di Horo AI, come nella grafica approvata.
struct RootView: View {
    @State private var selection: AppTab = .today
    @State private var isAssistantPresented = false

    var body: some View {
        TabView(selection: $selection) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                screen(for: tab)
                    .tag(tab)
                    .toolbar(.hidden, for: .tabBar)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HoroTabBar(selection: $selection) {
                isAssistantPresented = true
            }
        }
        .sheet(isPresented: $isAssistantPresented) {
            AssistantView()
        }
        .tint(HoroColor.ink)
    }

    @ViewBuilder
    private func screen(for tab: AppTab) -> some View {
        switch tab {
        case .today: TodayView()
        case .clients: ClientsView()
        case .trends: TrendsView()
        case .profile: ProfileView()
        }
    }
}

#if DEBUG
#Preview {
    RootView()
        .environment(AppSession.preview())
}
#endif
