import SwiftUI

/// Schermata principale: le quattro sezioni, la barra in vetro
/// e il pulsante rotondo di Horo AI, come nella grafica approvata.
struct RootView: View {
    @State private var clients: ClientsModel
    @State private var chrome = ChromeState()
    @State private var selection: AppTab = .today
    @State private var isAssistantPresented = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(clients: ClientsModel) {
        _clients = State(initialValue: clients)
        #if DEBUG
        if UITestSession.screen != nil {
            _selection = State(initialValue: .clients)
        }
        #endif
    }

    var body: some View {
        TabView(selection: $selection) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                screen(for: tab)
                    .tag(tab)
                    .toolbar(.hidden, for: .tabBar)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !chrome.hidesTabBar {
                HoroTabBar(selection: $selection) {
                    isAssistantPresented = true
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0), value: chrome.hidesTabBar)
        .overlay(alignment: .bottom) {
            ToastHost(toast: $clients.toast)
                .padding(.bottom, chrome.hidesTabBar ? HoroSpacing.l : 88)
        }
        .sheet(isPresented: $isAssistantPresented) {
            AssistantView()
        }
        .environment(clients)
        .environment(chrome)
        .tint(HoroColor.ink)
        .task { clients.start() }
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

/// Stato condiviso della cornice: le schermate spinte (come la scheda cliente)
/// nascondono la barra in basso, come nella grafica.
@Observable
final class ChromeState {
    private var hiders = 0

    var hidesTabBar: Bool { hiders > 0 }

    func hideTabBar() { hiders += 1 }
    func showTabBar() { hiders = max(0, hiders - 1) }
}

extension View {
    /// Nasconde la barra in basso finché questa schermata è visibile.
    func hidesHoroTabBar() -> some View {
        modifier(HidesTabBarModifier())
    }
}

private struct HidesTabBarModifier: ViewModifier {
    @Environment(ChromeState.self) private var chrome

    func body(content: Content) -> some View {
        content
            .onAppear { chrome.hideTabBar() }
            .onDisappear { chrome.showTabBar() }
    }
}

#if DEBUG
#Preview {
    RootView(clients: .preview())
        .environment(AppSession.preview())
}
#endif
