import SwiftUI

/// "Clienti di oggi": card in vetro con le clienti in posa o servite oggi,
/// una per pagina, con la salute del capello come nella grafica.
struct TodayHero: View {
    let clients: [Client]
    let timers: [PosaTimer]
    let onOpen: (String) -> Void

    @State private var currentID: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Al massimo dieci pagine: oltre, la lista completa sta in Clienti.
    private var pages: [Client] { Array(clients.prefix(10)) }

    var body: some View {
        VStack(alignment: .leading, spacing: HoroSpacing.m) {
            SectionTitle("Clienti di oggi")
            if pages.isEmpty {
                EmptyStateCard(
                    systemImage: "person.2",
                    title: "Nessuna cliente oggi",
                    message: "Quando avvii una posa o salvi una formula, la cliente compare qui."
                )
            } else {
                VStack(spacing: HoroSpacing.s) {
                    ScrollView(.horizontal) {
                        LazyHStack(alignment: .top, spacing: 0) {
                            ForEach(pages) { client in
                                TodayClientPage(client: client, subtitle: subtitle(for: client)) {
                                    onOpen(client.id)
                                }
                                .containerRelativeFrame(.horizontal)
                                .id(client.id)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.paging)
                    .scrollPosition(id: $currentID)
                    .scrollIndicators(.hidden)

                    if pages.count > 1 {
                        dots
                    }
                }
                .padding(.vertical, HoroSpacing.l + 2)
                .glassEffect(.regular.tint(.white.opacity(0.35)), in: .rect(cornerRadius: HoroRadius.hero))
            }
        }
    }

    private var dots: some View {
        HStack(spacing: 0) {
            ForEach(Array(pages.enumerated()), id: \.element.id) { index, client in
                let isCurrent = (currentID ?? pages.first?.id) == client.id
                Button {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0)) {
                        currentID = client.id
                    }
                } label: {
                    Capsule()
                        .fill(isCurrent ? HoroColor.ink : HoroColor.ink.opacity(0.18))
                        .frame(width: isCurrent ? 22 : 8, height: 8)
                        .frame(width: 34, height: HoroSize.touchMin)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cliente \(index + 1) di \(pages.count): \(client.fullName)")
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
        .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0), value: currentID)
    }

    private func subtitle(for client: Client) -> String {
        if timers.contains(where: { $0.clientID == client.id }) {
            return String(localized: "In posa ora")
        }
        if let last = client.lastServiceAt {
            return String(localized: "Oggi alle \(last.formatted(.dateTime.hour().minute()))")
        }
        return String(localized: "Oggi")
    }
}

/// Una pagina del carosello: chi è, il tono e la salute del capello.
private struct TodayClientPage: View {
    let client: Client
    let subtitle: String
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(spacing: 14) {
                HStack(spacing: HoroSpacing.m) {
                    ClientAvatar(initials: client.initials, seed: client.id)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(client.fullName)
                            .font(HoroFont.rowTitle)
                            .foregroundStyle(HoroColor.ink)
                            .lineLimit(1)
                        Text(subtitle)
                            .font(HoroFont.bodySmall)
                            .foregroundStyle(HoroColor.ink2)
                            .lineLimit(1)
                    }
                    Spacer(minLength: HoroSpacing.s)
                    HStack(spacing: 6) {
                        ToneSwatch(code: client.tone, size: 26)
                        Text(verbatim: client.tone)
                            .font(HoroFont.bodyStrong)
                            .foregroundStyle(HoroColor.ink)
                    }
                    .padding(.leading, 4)
                    .padding(.trailing, 12)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.75), in: .capsule)
                }
                if let health = client.health {
                    HealthSummary(health: health)
                } else {
                    HoroTip(text: String(localized: "Ancora nessun dato sul capello: la prima analisi arriva con il primo servizio."))
                }
            }
            .padding(.horizontal, HoroSpacing.l + 2)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(client.fullName), \(subtitle), tono \(client.tone)")
        .accessibilityHint("Apre la scheda cliente")
        .accessibilityAddTraits(.isButton)
    }
}

/// "La tua settimana": i sette giorni e quante clienti hai servito.
struct WeekCard: View {
    let clients: [Client]
    let now: Date

    private var calendar: Calendar { TodaySummary.italianCalendar }
    private var days: [TodaySummary.Day] { TodaySummary.week(of: now, calendar: calendar) }

    var body: some View {
        let days = days
        let served = TodaySummary.servedThisWeek(clients, now: now, calendar: calendar)
        let total = clients.count
        GlassCard {
            VStack(alignment: .leading, spacing: HoroSpacing.l) {
                HStack(alignment: .firstTextBaseline) {
                    Text("La tua settimana")
                        .font(HoroFont.cardTitle)
                        .foregroundStyle(HoroColor.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if let first = days.first?.date, let last = days.last?.date {
                        Text(verbatim: Self.range(first, last))
                            .font(HoroFont.bodySmall)
                            .foregroundStyle(HoroColor.ink2)
                    }
                }

                HStack(spacing: 0) {
                    ForEach(days) { day in
                        DayCircle(day: day, hasService: hasService(on: day.date))
                            .frame(maxWidth: .infinity)
                    }
                }

                VStack(alignment: .leading, spacing: HoroSpacing.s) {
                    HStack {
                        Text("Clienti servite")
                            .font(HoroFont.bodySmall)
                            .foregroundStyle(HoroColor.ink2)
                        Spacer()
                        Text("\(served) di \(total)")
                            .font(HoroFont.bodyStrong)
                            .monospacedDigit()
                            .foregroundStyle(HoroColor.ink)
                    }
                    ProgressBar(value: total == 0 ? 0 : Double(served) / Double(total))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Clienti servite questa settimana: \(served) di \(total)")
            }
        }
    }

    private func hasService(on day: Date) -> Bool {
        clients.contains { client in
            guard let last = client.lastServiceAt else { return false }
            return calendar.isDate(last, inSameDayAs: day)
        }
    }

    static func range(_ first: Date, _ last: Date) -> String {
        let style = Date.FormatStyle(locale: Locale(identifier: "it_IT")).day().month(.abbreviated)
        return "\(first.formatted(style)) – \(last.formatted(style))"
    }
}

private struct DayCircle: View {
    let day: TodaySummary.Day
    let hasService: Bool

    var body: some View {
        VStack(spacing: 6) {
            Text(verbatim: day.date.formatted(Date.FormatStyle(locale: Locale(identifier: "it_IT")).weekday(.abbreviated)).uppercased())
                .font(HoroFont.label)
                .foregroundStyle(day.kind == .today ? HoroColor.ink : HoroColor.ink2)
            Text(verbatim: day.date.formatted(.dateTime.day()))
                .font(day.kind == .today ? HoroFont.bodyStrong : HoroFont.bodySmall)
                .monospacedDigit()
                .foregroundStyle(HoroColor.ink)
                .frame(width: 38, height: 38)
                .background { background }
            Circle()
                .fill(hasService ? HoroColor.gold : .clear)
                .frame(width: 5, height: 5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var background: some View {
        switch day.kind {
        case .past:
            Circle().fill(HoroColor.fill1)
        case .today:
            Circle()
                .fill(HoroColor.goldMetal)
                .shadow(color: HoroColor.glowGold, radius: 8, y: 3)
        case .future:
            Circle().strokeBorder(HoroColor.line, lineWidth: 1)
        }
    }

    private var accessibilityText: String {
        let name = day.date.formatted(Date.FormatStyle(locale: Locale(identifier: "it_IT")).weekday(.wide).day())
        let prefix = day.kind == .today ? String(localized: "Oggi, \(name)") : name
        return hasService ? String(localized: "\(prefix): con servizi") : prefix
    }
}

private struct ProgressBar: View {
    let value: Double

    var body: some View {
        Capsule()
            .fill(HoroColor.fill2)
            .frame(height: 8)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(HoroColor.goldMetal)
                        .frame(width: max(value > 0 ? 8 : 0, proxy.size.width * min(1, value)))
                }
            }
            .accessibilityHidden(true)
    }
}

/// Card "Horo AI sta imparando il tuo stile": quante ricette mancano.
struct LearnCard: View {
    let recipesCount: Int

    private var goal: Int { TodaySummary.recipesToLearn }
    private var shown: Int { min(recipesCount, goal) }
    private var isDone: Bool { recipesCount >= goal }

    var body: some View {
        GlassCard {
            HStack(spacing: HoroSpacing.l) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(isDone ? "Horo AI conosce il tuo stile" : "Horo AI sta imparando il tuo stile")
                        .font(HoroFont.cardTitle)
                        .foregroundStyle(HoroColor.ink)
                    Text(message)
                        .font(HoroFont.bodySmall)
                        .foregroundStyle(HoroColor.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: HoroSpacing.s)
                ZStack {
                    Circle().stroke(HoroColor.fill2, lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: Double(shown) / Double(goal))
                        .stroke(HoroColor.gold, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text(verbatim: "\(shown)/\(goal)")
                        .font(HoroFont.ringValue)
                        .monospacedDigit()
                        .foregroundStyle(HoroColor.ink)
                }
                .padding(3)
                .frame(width: 64, height: 64)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(isDone ? String(localized: "Horo AI conosce il tuo stile") : String(localized: "Horo AI sta imparando il tuo stile")). \(message)")
        }
    }

    private var message: String {
        if isDone {
            return String(localized: "Le tue ricette salvate guidano le proposte.")
        }
        let missing = goal - recipesCount
        return missing == 1
            ? String(localized: "Salva ancora 1 ricetta per proposte nel tuo stile.")
            : String(localized: "Salva ancora \(missing) ricette per proposte nel tuo stile.")
    }
}
