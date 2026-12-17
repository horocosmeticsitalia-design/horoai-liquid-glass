import SwiftUI

/// Schermata principale: le quattro sezioni, la barra in vetro
/// e il pulsante rotondo di Horo AI, come nella grafica approvata.
struct RootView: View {
    @State private var clients: ClientsModel
    @State private var formulas: FormulasModel
    @State private var timers: TimersModel
    @State private var chrome = ChromeState()
    @State private var selection: AppTab = .today
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(clients: ClientsModel, formulas: FormulasModel, timers: TimersModel) {
        _clients = State(initialValue: clients)
        _formulas = State(initialValue: formulas)
        _timers = State(initialValue: timers)
        #if DEBUG
        if let screen = UITestSession.screen {
            let onToday = screen.hasPrefix("formula") || screen.hasPrefix("freeService") || screen == "today" || screen.hasPrefix("timers")
            _selection = State(initialValue: screen == "trends" ? .trends : screen == "profile" ? .profile : onToday ? .today : .clients)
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
                    chrome.isAssistantPresented = true
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0), value: chrome.hidesTabBar)
        .overlay(alignment: .bottom) {
            // Con "Crea formula" aperta l'avviso compare lì, non qui sotto.
            if chrome.formulaRequest == nil {
                ToastHost(toast: $clients.toast)
                    .padding(.bottom, chrome.hidesTabBar ? HoroSpacing.l : 88)
            }
        }
        .sheet(isPresented: $chrome.isAssistantPresented) {
            AssistantView()
        }
        .fullScreenCover(item: $chrome.formulaRequest) { request in
            CreateFormulaView(request: request)
                .environment(clients)
                .environment(formulas)
                .environment(timers)
        }
        .environment(clients)
        .environment(formulas)
        .environment(timers)
        .environment(chrome)
        .tint(HoroColor.ink)
        .task {
            let toasts = clients
            formulas.notify = { [weak toasts] toast in toasts?.toast = toast }
            timers.notify = { [weak toasts] toast in toasts?.toast = toast }
            clients.start()
            formulas.start()
            timers.start()
            #if DEBUG
            openFormulaForScreenshots()
            #endif
        }
    }

    #if DEBUG
    /// Apre "Crea formula" a un passo preciso per le foto delle schermate e i test.
    private func openFormulaForScreenshots() {
        switch UITestSession.screen {
        case "formula": chrome.formulaRequest = FormulaRequest()
        case "formula:giulia": chrome.formulaRequest = FormulaRequest(clientID: "giulia")
        case "formula:proposal": chrome.formulaRequest = FormulaRequest(clientID: "chiara", targetTone: "8.3")
        default: break
        }
    }
    #endif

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
    /// Se impostata, si apre "Crea formula" a tutto schermo.
    var formulaRequest: FormulaRequest?
    /// Se vero, si apre Horo AI (dalla stella o da "Chiedi" nella scheda cliente).
    var isAssistantPresented = false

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
    RootView(clients: .preview(), formulas: .preview(), timers: .preview())
        .environment(AppSession.preview())
}
#endif
