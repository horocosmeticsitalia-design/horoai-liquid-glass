import SwiftUI

/// "Le tue ricette" in Oggi: tessere in vetro su tre colonne.
struct RecipesSection: View {
    let recipes: [Recipe]
    let onOpen: (Recipe) -> Void
    let onNew: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.m) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle("Le tue ricette")
                Spacer()
                Button("Nuova", systemImage: "plus", action: onNew)
                    .font(HoroFont.body)
                    .foregroundStyle(HoroColor.goldText)
                    .frame(minHeight: HoroSize.touchMin)
                    .accessibilityLabel("Nuova formula")
            }
            if recipes.isEmpty {
                EmptyStateCard(
                    systemImage: "square.stack",
                    title: "Nessuna ricetta",
                    message: "Dalla proposta di una formula tocca «Salva come ricetta» per ritrovarla qui."
                )
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(recipes) { recipe in
                        RecipeTile(recipe: recipe) { onOpen(recipe) }
                    }
                }
            }
        }
    }
}

private struct RecipeTile: View {
    let recipe: Recipe
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: HoroSpacing.s) {
                RecipeSwatches(formula: recipe.formula, size: 28)
                Text(recipe.name)
                    .font(HoroFont.bodyStrong)
                    .foregroundStyle(HoroColor.ink)
                    .lineLimit(2, reservesSpace: true)
                Text(recipe.formula.summary)
                    .font(HoroFont.label.weight(.regular))
                    .monospacedDigit()
                    .foregroundStyle(HoroColor.ink2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(HoroSpacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular.tint(.white.opacity(0.35)).interactive(), in: .rect(cornerRadius: HoroRadius.tile))
            .contentShape(.rect(cornerRadius: HoroRadius.tile))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(recipe.name), \(recipe.formula.summary)")
        .accessibilityAddTraits(.isButton)
    }
}

/// Campioni sovrapposti dei colori della ricetta (al massimo due).
struct RecipeSwatches: View {
    let formula: Formula
    let size: CGFloat

    var body: some View {
        HStack(spacing: -size * 0.3) {
            ForEach(Array(formula.colors.prefix(2).enumerated()), id: \.offset) { _, portion in
                ToneSwatch(code: portion.tone, size: size)
                    .overlay { Circle().strokeBorder(.white, lineWidth: size > 40 ? 3 : 2) }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Foglio di una ricetta: campioni, dosi e "Usa in una formula".
struct RecipeSheet: View {
    let recipe: Recipe
    let onUse: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: HoroSpacing.l) {
                    RecipeSwatches(formula: recipe.formula, size: 72)
                    VStack(alignment: .leading, spacing: HoroSpacing.xs) {
                        Text(recipe.name)
                            .font(HoroFont.pageTitle)
                            .tracking(HoroFont.Tracking.pageTitle)
                            .foregroundStyle(HoroColor.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text(recipe.formula.summary)
                            .font(HoroFont.body)
                            .monospacedDigit()
                            .foregroundStyle(HoroColor.ink2)
                    }
                    VStack(spacing: 0) {
                        ForEach(Array(recipe.formula.colors.enumerated()), id: \.offset) { _, portion in
                            let tone = HairTone.swatch(for: portion.tone)
                            RecipeLine(title: "\(tone.code) \(tone.name)", value: "\(portion.grams) g")
                            Divider().overlay(HoroColor.fill1)
                        }
                        RecipeLine(title: String(localized: "Ossidante \(recipe.formula.oxidantVol) vol"), value: "\(recipe.formula.oxidantGrams) g")
                        Divider().overlay(HoroColor.fill1)
                        RecipeLine(title: String(localized: "Tempo di posa"), value: "\(recipe.formula.minutes) min")
                    }
                    .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))
                    HoroTip(text: String(localized: "Scegli la cliente: la proposta si adatta al suo tono e alla salute delle punte."))
                }
                .padding(.horizontal, HoroSpacing.screen)
                .padding(.top, HoroSpacing.s)
                .padding(.bottom, HoroSpacing.section)
            }
            .background(HoroColor.page)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Chiudi", systemImage: "xmark") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button("Usa in una formula", action: onUse)
                    .buttonStyle(.horoGold)
                    .padding(.horizontal, HoroSpacing.screen)
                    .padding(.vertical, HoroSpacing.s)
            }
        }
        .presentationDetents([.large])
        .presentationBackground(HoroColor.page)
    }
}

private struct RecipeLine: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .font(HoroFont.listTitle)
                .foregroundStyle(HoroColor.ink)
            Spacer()
            Text(verbatim: value)
                .font(HoroFont.zoneValue)
                .monospacedDigit()
                .foregroundStyle(HoroColor.ink)
        }
        .padding(.horizontal, HoroSpacing.l)
        .frame(minHeight: 56)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview {
    RecipesSection(recipes: FakeClientStore.sampleRecipes, onOpen: { _ in }, onNew: {})
        .padding()
        .background { HaloBackground() }
}
#endif
