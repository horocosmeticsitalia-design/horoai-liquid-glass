import SwiftUI

/// Struttura comune delle schermate: aloni sullo sfondo, titolo grande, contenuto che scorre.
struct ScreenScaffold<Content: View, Toolbar: ToolbarContent>: View {
    let title: LocalizedStringKey
    @ViewBuilder var content: Content
    @ToolbarContentBuilder var toolbar: Toolbar

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: HoroSpacing.section) {
                    content
                }
                .padding(.horizontal, HoroSpacing.screen)
                .padding(.bottom, HoroSpacing.section)
            }
            .background { HaloBackground() }
            .navigationTitle(title)
            .toolbar { toolbar }
        }
    }
}

extension ScreenScaffold where Toolbar == ToolbarItem<Void, EmptyView> {
    init(title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
        self.toolbar = ToolbarItem(placement: .automatic) { EmptyView() }
    }
}

/// Titolo di sezione (h2).
struct SectionTitle: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(HoroFont.sectionTitle)
            .tracking(HoroFont.Tracking.sectionTitle)
            .foregroundStyle(HoroColor.ink)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Riquadro vuoto in vetro: dice cosa comparirà qui.
struct EmptyStateCard: View {
    let systemImage: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey

    var body: some View {
        GlassCard {
            HStack(alignment: .top, spacing: HoroSpacing.m + 2) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(HoroColor.goldIcon)
                    .frame(width: HoroSize.touchMin, height: HoroSize.touchMin)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: HoroSpacing.xs + 2) {
                    Text(title)
                        .font(HoroFont.rowTitle)
                        .foregroundStyle(HoroColor.ink)
                    Text(message)
                        .font(HoroFont.bodySmall)
                        .foregroundStyle(HoroColor.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
