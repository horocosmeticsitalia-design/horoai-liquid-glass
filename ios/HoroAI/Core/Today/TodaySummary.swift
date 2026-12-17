import Foundation

/// Calcoli della home: chi sono le clienti di oggi e com'è andata la settimana.
/// Funzioni pure, senza rete: si provano nei test con date fisse.
enum TodaySummary {
    /// Clienti in posa adesso o servite oggi: prima chi è in posa, poi le più recenti.
    static func clientsOfToday(_ clients: [Client], timers: [PosaTimer], now: Date, calendar: Calendar = .current) -> [Client] {
        let inPosa = Set(timers.compactMap(\.clientID))
        return clients
            .filter { inPosa.contains($0.id) || $0.hadServiceToday(now: now, calendar: calendar) }
            .sorted { lhs, rhs in
                let lhsPosa = inPosa.contains(lhs.id)
                if lhsPosa != inPosa.contains(rhs.id) { return lhsPosa }
                return (lhs.lastServiceAt ?? .distantPast) > (rhs.lastServiceAt ?? .distantPast)
            }
    }

    /// Calendario all'italiana: la settimana parte dal lunedì.
    static var italianCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "it_IT")
        calendar.timeZone = .current
        calendar.firstWeekday = 2
        return calendar
    }

    struct Day: Identifiable, Equatable {
        enum Kind: Equatable {
            case past
            case today
            case future
        }

        let date: Date
        let kind: Kind
        var id: Date { date }
    }

    /// I sette giorni della settimana di `now`, da lunedì a domenica.
    static func week(of now: Date, calendar: Calendar = italianCalendar) -> [Day] {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: now) else { return [] }
        let today = calendar.startOfDay(for: now)
        return (0..<7).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: interval.start) else { return nil }
            let kind: Day.Kind = date < today ? .past : calendar.isDate(date, inSameDayAs: today) ? .today : .future
            return Day(date: date, kind: kind)
        }
    }

    /// Clienti con l'ultimo servizio in questa settimana.
    static func servedThisWeek(_ clients: [Client], now: Date, calendar: Calendar = italianCalendar) -> Int {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        return clients.filter { client in
            guard let last = client.lastServiceAt else { return false }
            return interval.contains(last)
        }.count
    }

    /// Ricette che servono perché Horo AI conosca il tuo stile.
    static let recipesToLearn = 5
}
