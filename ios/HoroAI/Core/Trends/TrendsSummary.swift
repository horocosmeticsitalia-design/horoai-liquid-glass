import Foundation

/// Calcoli di Andamento: servizi per giorno o per settimana, toni più usati,
/// salute media. Funzioni pure, provate nei test con date fisse.
enum TrendsSummary {
    enum Period: String, CaseIterable, Identifiable, Sendable {
        case week
        case month

        var id: String { rawValue }
    }

    /// Una colonna del grafico. `count` è nil per i giorni che devono ancora venire.
    struct Bar: Identifiable, Equatable {
        let label: String
        let accessibilityLabel: String
        let count: Int?
        let isCurrent: Bool
        var id: String { label }
    }

    struct ToneCount: Identifiable, Equatable {
        let tone: String
        let services: Int
        var id: String { tone }
    }

    struct HealthAverage: Equatable {
        let roots: Int
        let lengths: Int
        let ends: Int
        let clients: Int

        var score: Int { Int((Double(roots + lengths + ends) / 3).rounded()) }
    }

    private static let italian = Locale(identifier: "it_IT")

    /// Da quando servono i servizi: l'inizio della settimana o del mese, il più lontano.
    static func since(now: Date, calendar: Calendar = TodaySummary.italianCalendar) -> Date {
        let week = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        let month = calendar.dateInterval(of: .month, for: now)?.start ?? now
        return min(week, month)
    }

    static func interval(_ period: Period, now: Date, calendar: Calendar = TodaySummary.italianCalendar) -> DateInterval? {
        calendar.dateInterval(of: period == .week ? .weekOfYear : .month, for: now)
    }

    static func services(_ services: [ServiceActivity], in period: Period, now: Date, calendar: Calendar = TodaySummary.italianCalendar) -> [ServiceActivity] {
        guard let interval = interval(period, now: now, calendar: calendar) else { return [] }
        return services.filter { interval.contains($0.date) && $0.date <= now }
    }

    /// Settimana: un giorno per colonna. Mese: una colonna per settimana del mese.
    static func bars(_ services: [ServiceActivity], period: Period, now: Date, calendar: Calendar = TodaySummary.italianCalendar) -> [Bar] {
        let today = calendar.startOfDay(for: now)
        switch period {
        case .week:
            return TodaySummary.week(of: now, calendar: calendar).map { day in
                let count = services.filter { calendar.isDate($0.date, inSameDayAs: day.date) }.count
                let label = day.date.formatted(Date.FormatStyle(locale: italian).weekday(.abbreviated)).uppercased()
                let name = day.date.formatted(Date.FormatStyle(locale: italian).weekday(.wide))
                return Bar(
                    label: label,
                    accessibilityLabel: day.kind == .future
                        ? String(localized: "\(name): deve ancora venire")
                        : servicesText(name, count),
                    count: day.kind == .future ? nil : count,
                    isCurrent: day.kind == .today
                )
            }
        case .month:
            guard let month = calendar.dateInterval(of: .month, for: now) else { return [] }
            var bars: [Bar] = []
            var start = month.start
            while start < month.end {
                let weekEnd = calendar.dateInterval(of: .weekOfYear, for: start)?.end ?? month.end
                let end = min(weekEnd, month.end)
                let first = calendar.component(.day, from: start)
                let last = calendar.component(.day, from: end.addingTimeInterval(-1))
                let label = first == last ? "\(first)" : "\(first)–\(last)"
                let count = services.filter { $0.date >= start && $0.date < end }.count
                let isFuture = start > today
                bars.append(Bar(
                    label: label,
                    accessibilityLabel: isFuture
                        ? String(localized: "Dal \(first) al \(last): deve ancora venire")
                        : servicesText(String(localized: "Dal \(first) al \(last)"), count),
                    count: isFuture ? nil : count,
                    isCurrent: today >= start && today < end
                ))
                start = end
            }
            return bars
        }
    }

    private static func servicesText(_ name: String, _ count: Int) -> String {
        count == 1 ? String(localized: "\(name): 1 servizio") : String(localized: "\(name): \(count) servizi")
    }

    /// I toni che compaiono in più servizi: ogni servizio conta una volta per tono.
    static func topTones(_ services: [ServiceActivity], limit: Int = 4) -> [ToneCount] {
        var counts: [String: Int] = [:]
        for service in services {
            for tone in Set(service.tones) {
                counts[tone, default: 0] += 1
            }
        }
        return counts
            .map { ToneCount(tone: $0.key, services: $0.value) }
            .sorted { $0.services != $1.services ? $0.services > $1.services : $0.tone < $1.tone }
            .prefix(limit)
            .map { $0 }
    }

    /// Media delle zone sulle clienti con almeno un'analisi. Nil se non ce n'è nessuna.
    static func healthAverage(_ clients: [Client]) -> HealthAverage? {
        let readings = clients.compactMap(\.health)
        guard !readings.isEmpty else { return nil }
        func average(_ value: (HairHealth) -> Int) -> Int {
            Int((Double(readings.map(value).reduce(0, +)) / Double(readings.count)).rounded())
        }
        return HealthAverage(roots: average(\.roots), lengths: average(\.lengths), ends: average(\.ends), clients: readings.count)
    }

    /// Nome del periodo per il selettore: "Settimana" e il mese corrente.
    static func title(_ period: Period, now: Date) -> String {
        switch period {
        case .week: String(localized: "Settimana")
        case .month: now.formatted(Date.FormatStyle(locale: italian).month(.wide)).capitalized(with: italian)
        }
    }

    /// Da quando si conta: "da lunedì a oggi", "dal 1° dicembre".
    static func rangeText(_ period: Period, now: Date, calendar: Calendar = TodaySummary.italianCalendar) -> String {
        switch period {
        case .week:
            String(localized: "da lunedì a oggi")
        case .month:
            String(localized: "dal 1° \(now.formatted(Date.FormatStyle(locale: italian).month(.wide)))")
        }
    }
}
