import SwiftUI

/// Home: saluto, timer in posa e clienti della giornata.
/// I dati veri arrivano con l'accesso (tappa 4) e le schede clienti (tappa 5).
struct TodayView: View {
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

                    VStack(alignment: .leading, spacing: HoroSpacing.m) {
                        SectionTitle("In posa ora")
                        EmptyStateCard(
                            systemImage: "timer",
                            title: "Nessun timer attivo",
                            message: "Quando avvii una posa, qui vedi il tempo che manca."
                        )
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
        }
    }
}

#Preview {
    TodayView()
}
