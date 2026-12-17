import SwiftUI

/// Andamento: servizi della settimana o del mese, salute media e toni più usati.
/// Conta solo i servizi registrati con una formula: nessun numero inventato.
struct TrendsView: View {
    @Environment(ClientsModel.self) private var clients
    @State private var activity = SalonActivity()
    @State private var period: TrendsSummary.Period = .week

    var body: some View {
        ScreenScaffold(title: "Andamento") {
            TimelineView(.everyMinute) { context in
                content(now: context.date)
            }
        }
        .onAppear { activity.follow(in: clients, now: .now) }
        .onDisappear { activity.stop() }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        let services = TrendsSummary.services(activity.services, in: period, now: now)
        VStack(alignment: .leading, spacing: 22) {
            Picker("Periodo", selection: $period) {
                ForEach(TrendsSummary.Period.allCases) { item in
                    Text(TrendsSummary.title(item, now: now)).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .controlSize(.large)

            if let error = activity.error, activity.services.isEmpty {
                EmptyStateCard(systemImage: "wifi.exclamationmark", title: "Andamento non disponibile", message: LocalizedStringKey(error.message))
            }

            HStack(spacing: HoroSpacing.m) {
                StatTile(title: "Servizi", value: "\(services.count)", detail: TrendsSummary.rangeText(period, now: now))
                StatTile(
                    title: "Clienti servite",
                    value: "\(Set(services.map(\.clientID)).count)",
                    detail: String(localized: "su \(clients.clients.count) in archivio")
                )
            }

            ServicesChart(
                title: period == .week ? "Servizi della settimana" : "Servizi del mese",
                bars: TrendsSummary.bars(activity.services, period: period, now: now)
            )

            HealthAverageCard(average: TrendsSummary.healthAverage(clients.clients))

            TopTonesCard(tones: TrendsSummary.topTones(services))

            Text("Horo AI conta solo i servizi che registri con una formula.")
                .font(HoroFont.caption)
                .foregroundStyle(HoroColor.ink2)
        }
        .animation(.spring(duration: 0.3, bounce: 0), value: period)
    }
}

/// Servizi del salone da seguire mentre Andamento è aperto.
@Observable
final class SalonActivity {
    private(set) var services: [ServiceActivity] = []
    private(set) var error: DataError?
    @ObservationIgnored private var token: (any ListenerToken)?

    func follow(in model: ClientsModel, now: Date) {
        guard token == nil else { return }
        token = model.store.observeSalonServices(salonID: model.salonID, since: TrendsSummary.since(now: now)) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let list):
                services = list
                error = nil
            case .failure(let failure):
                error = failure
            }
        }
    }

    func stop() {
        token?.cancel()
        token = nil
    }
}

private struct StatTile: View {
    let title: LocalizedStringKey
    let value: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(HoroFont.bodySmall)
                .foregroundStyle(HoroColor.ink2)
            Text(verbatim: value)
                .font(HoroFont.greeting)
                .tracking(HoroFont.Tracking.greeting)
                .monospacedDigit()
                .foregroundStyle(HoroColor.ink)
                .contentTransition(.numericText())
            Text(detail)
                .font(HoroFont.caption)
                .foregroundStyle(HoroColor.ink2)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.card))
        .accessibilityElement(children: .combine)
    }
}

private struct ServicesChart: View {
    let title: LocalizedStringKey
    let bars: [TrendsSummary.Bar]

    private var maxCount: Int { max(1, bars.compactMap(\.count).max() ?? 1) }

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                Text(title)
                    .font(HoroFont.cardTitle)
                    .foregroundStyle(HoroColor.ink)
                    .accessibilityAddTraits(.isHeader)
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(bars) { bar in
                        column(bar)
                    }
                }
                .frame(height: 150)
            }
        }
    }

    private func column(_ bar: TrendsSummary.Bar) -> some View {
        VStack(spacing: 6) {
            Spacer(minLength: 0)
            Text(verbatim: bar.count.map(String.init) ?? "–")
                .font(HoroFont.label)
                .monospacedDigit()
                .foregroundStyle(HoroColor.ink2)
            Group {
                if let count = bar.count, count > 0 {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(bar.isCurrent ? AnyShapeStyle(HoroColor.goldMetal) : AnyShapeStyle(HoroColor.ink))
                        .frame(height: max(8, CGFloat(count) / CGFloat(maxCount) * 96))
                } else {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(HoroColor.line, lineWidth: 1)
                        .frame(height: 8)
                }
            }
            .frame(maxWidth: 30)
            Text(verbatim: bar.label)
                .font(HoroFont.label)
                .fontWeight(bar.isCurrent ? .bold : .semibold)
                .foregroundStyle(bar.isCurrent ? HoroColor.ink : HoroColor.ink2)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(bar.accessibilityLabel)
    }
}

private struct HealthAverageCard: View {
    let average: TrendsSummary.HealthAverage?

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: HoroSpacing.m) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Salute media delle clienti")
                        .font(HoroFont.cardTitle)
                        .foregroundStyle(HoroColor.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if let average {
                        Text(verbatim: "\(average.score)%")
                            .font(HoroFont.zoneValue)
                            .monospacedDigit()
                            .foregroundStyle(HoroColor.ink)
                    }
                }
                if let average {
                    zone(HairZone.roots.title, average.roots)
                    zone(HairZone.lengths.title, average.lengths)
                    zone(HairZone.ends.title, average.ends)
                    Text(average.clients == 1 ? "Su 1 cliente con analisi." : "Su \(average.clients) clienti con analisi.")
                        .font(HoroFont.caption)
                        .foregroundStyle(HoroColor.ink2)
                } else {
                    HoroTip(text: String(localized: "La media compare dopo la prima analisi del capello."))
                }
            }
        }
    }

    private func zone(_ title: String, _ value: Int) -> some View {
        let status = HealthStatus(value: value)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(status.dot).frame(width: 8, height: 8)
                    Text(title).foregroundStyle(HoroColor.ink2)
                }
                Spacer()
                Text(verbatim: "\(value)% · \(status.title.lowercased())")
                    .font(HoroFont.bodyStrong)
                    .monospacedDigit()
                    .foregroundStyle(HoroColor.ink)
            }
            .font(HoroFont.bodySmall)
            Capsule()
                .fill(HoroColor.fill1)
                .frame(height: 8)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule().fill(status.dot).frame(width: proxy.size.width * CGFloat(value) / 100)
                    }
                }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(value)%, \(status.title)")
    }
}

private struct TopTonesCard: View {
    let tones: [TrendsSummary.ToneCount]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Toni più usati")
                .font(HoroFont.cardTitle)
                .foregroundStyle(HoroColor.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 14)
                .padding(.bottom, HoroSpacing.xs)
            if tones.isEmpty {
                Text("Nessun servizio registrato in questo periodo.")
                    .font(HoroFont.bodySmall)
                    .foregroundStyle(HoroColor.ink2)
                    .padding(.vertical, HoroSpacing.m)
            }
            ForEach(Array(tones.enumerated()), id: \.element.id) { index, item in
                HStack(spacing: HoroSpacing.m) {
                    ToneSwatch(code: item.tone, size: 28)
                    Text(verbatim: "\(item.tone) \(HairTone.swatch(for: item.tone).name)")
                        .font(HoroFont.listTitle)
                        .foregroundStyle(HoroColor.ink)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(item.services == 1 ? "1 servizio" : "\(item.services) servizi")
                        .font(HoroFont.bodySmall)
                        .monospacedDigit()
                        .foregroundStyle(HoroColor.ink2)
                }
                .padding(.vertical, HoroSpacing.m)
                .overlay(alignment: .top) {
                    if index > 0 { Rectangle().fill(HoroColor.fill1).frame(height: 1) }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, HoroSpacing.l)
        .padding(.bottom, HoroSpacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.list))
    }
}

#if DEBUG
#Preview {
    TrendsView()
        .environment(ClientsModel.preview())
}
#endif
