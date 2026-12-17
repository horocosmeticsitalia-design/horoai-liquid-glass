import SwiftUI

/// Pagine che si aprono da Oggi.
enum TodayRoute: Hashable {
    case client(String)
    case timers
}

/// Home: saluto, clienti di oggi, pose in corso, settimana e ricette, come nella grafica.
struct TodayView: View {
    @Environment(FormulasModel.self) private var formulas
    @Environment(ClientsModel.self) private var clients
    @Environment(TimersModel.self) private var timers
    @Environment(ChromeState.self) private var chrome
    @State private var path: [TodayRoute] = []
    @State private var openRecipe: Recipe?
    @State private var pendingRequest: FormulaRequest?
    @State private var isFreeServicePresented = false

    init() {
        #if DEBUG
        if UITestSession.screen == "timers:all" {
            _path = State(initialValue: [.timers])
        }
        #endif
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: HoroSpacing.section) {
                    TimelineView(.everyMinute) { context in
                        let hour = Calendar.current.component(.hour, from: context.date)
                        VStack(alignment: .leading, spacing: HoroSpacing.xs) {
                            Text(context.date, format: .dateTime.weekday(.wide).day().month(.wide))
                                .font(HoroFont.body)
                                .foregroundStyle(HoroColor.ink2)
                            Text(Greeting(hour: hour).title)
                                .font(HoroFont.greeting)
                                .tracking(HoroFont.Tracking.greeting)
                                .foregroundStyle(HoroColor.ink)
                                .accessibilityAddTraits(.isHeader)
                        }
                    }
                    .padding(.top, HoroSpacing.m)

                    TimelineView(.everyMinute) { context in
                        TodayHero(
                            clients: TodaySummary.clientsOfToday(clients.clients, timers: timers.timers, now: context.date),
                            timers: timers.timers
                        ) { clientID in
                            path.append(.client(clientID))
                        }
                    }

                    HStack(spacing: 10) {
                        Button("Servizio libero", systemImage: "timer") {
                            isFreeServicePresented = true
                        }
                        .buttonStyle(.horoInk)
                        Button("Crea formula", systemImage: "sparkles") {
                            chrome.formulaRequest = FormulaRequest()
                        }
                        .buttonStyle(.horoGold)
                    }

                    PosaSection {
                        path.append(.timers)
                    }

                    TimelineView(.everyMinute) { context in
                        WeekCard(clients: clients.clients, now: context.date)
                    }

                    LearnCard(recipesCount: formulas.recipes.count)

                    RecipesSection(recipes: formulas.recipes) { recipe in
                        openRecipe = recipe
                    } onNew: {
                        chrome.formulaRequest = FormulaRequest()
                    }
                }
                .padding(.horizontal, HoroSpacing.screen)
                .padding(.bottom, HoroSpacing.section)
            }
            .background { HaloBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: TodayRoute.self) { route in
                switch route {
                case .client(let clientID): ClientDetailView(clientID: clientID)
                case .timers: AllTimersView()
                }
            }
            .sheet(isPresented: $isFreeServicePresented) {
                FreeServiceSheet()
                    .presentationDetents([.large])
            }
            .sheet(item: $openRecipe, onDismiss: {
                // Si apre "Crea formula" solo quando il foglio è sparito del tutto.
                if let pendingRequest {
                    chrome.formulaRequest = pendingRequest
                    self.pendingRequest = nil
                }
            }) { recipe in
                RecipeSheet(recipe: recipe) {
                    pendingRequest = FormulaRequest(recipe: recipe)
                    openRecipe = nil
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    TodayView()
        .environment(FormulasModel.preview())
        .environment(TimersModel.preview())
        .environment(ClientsModel.preview())
        .environment(ChromeState())
}
#endif
