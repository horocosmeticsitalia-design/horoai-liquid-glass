import SwiftUI

/// "Tutti i timer": le pose del salone con i comandi, come nella grafica.
struct AllTimersView: View {
    @Environment(TimersModel.self) private var timers
    @Environment(ClientsModel.self) private var clients
    @State private var isFreeServicePresented = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(subtitle)
                    .font(HoroFont.body)
                    .foregroundStyle(HoroColor.ink2)
                if timers.timers.isEmpty {
                    GlassCard {
                        VStack(spacing: HoroSpacing.m) {
                            Text("Nessuna posa in corso")
                                .font(HoroFont.listTitle)
                                .foregroundStyle(HoroColor.ink)
                            Text("I timer partono quando avvii una posa.")
                                .font(HoroFont.bodySmall)
                                .foregroundStyle(HoroColor.ink2)
                            Button("Servizio libero") { isFreeServicePresented = true }
                                .buttonStyle(.horoInk)
                                .frame(maxWidth: 220)
                        }
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                    }
                } else {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        VStack(spacing: 14) {
                            ForEach(timers.sortedTimers(at: context.date)) { timer in
                                PosaTimerCard(
                                    timer: timer,
                                    clientName: timer.clientID.flatMap(clients.client(id:))?.fullName,
                                    now: context.date
                                )
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, HoroSpacing.screen)
            .padding(.bottom, HoroSpacing.section)
        }
        .background { HaloBackground() }
        .navigationTitle("Tutti i timer")
        .navigationBarTitleDisplayMode(.large)
        .hidesHoroTabBar()
        .sheet(isPresented: $isFreeServicePresented) {
            FreeServiceSheet()
        }
    }

    private var subtitle: String {
        switch timers.timers.count {
        case 0: String(localized: "Nessuna posa in corso")
        case 1: String(localized: "1 posa in corso")
        default: String(localized: "\(timers.timers.count) pose in corso")
        }
    }
}
