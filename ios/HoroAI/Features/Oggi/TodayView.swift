import SwiftUI

/// Home: saluto, "Crea formula", timer in posa, ricette e clienti della giornata.
struct TodayView: View {
    @Environment(FormulasModel.self) private var formulas
    @Environment(ChromeState.self) private var chrome
    @State private var openRecipe: Recipe?
    @State private var pendingRequest: FormulaRequest?

    var body: some View {
        NavigationStack {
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

                    Button("Crea formula", systemImage: "sparkles") {
                        chrome.formulaRequest = FormulaRequest()
                    }
                    .buttonStyle(.horoGold)

                    VStack(alignment: .leading, spacing: HoroSpacing.m) {
                        SectionTitle("In posa ora")
                        EmptyStateCard(
                            systemImage: "timer",
                            title: "Nessun timer attivo",
                            message: "Quando avvii una posa, qui vedi il tempo che manca."
                        )
                    }

                    RecipesSection(recipes: formulas.recipes) { recipe in
                        openRecipe = recipe
                    } onNew: {
                        chrome.formulaRequest = FormulaRequest()
                    }

                    VStack(alignment: .leading, spacing: HoroSpacing.m) {
                        SectionTitle("Clienti di oggi")
                        EmptyStateCard(
                            systemImage: "person.2",
                            title: "Ancora nessuna cliente",
                            message: "Le clienti che aggiungi compaiono qui, con la loro formula."
                        )
                    }
                }
                .padding(.horizontal, HoroSpacing.screen)
                .padding(.bottom, HoroSpacing.section)
            }
            .background { HaloBackground() }
            .toolbar(.hidden, for: .navigationBar)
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
        .environment(ChromeState())
}
#endif
