import Foundation
import Testing
@testable import HoroAI

struct TodaySummaryTests {
    /// Mercoledì 16 dicembre 2026, ore 10, in ora di Roma.
    private let calendar: Calendar = {
        var calendar = TodaySummary.italianCalendar
        calendar.timeZone = TimeZone(identifier: "Europe/Rome") ?? .gmt
        return calendar
    }()

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 10)) ?? .distantPast
    }

    private func client(_ id: String, last: Date?) -> Client {
        Client(id: id, firstName: id, lastName: "Prova", tone: "6.3", health: nil,
               consents: ClientConsents(data: true, photos: false), phone: nil, notes: nil,
               lastServiceAt: last, recall: false, createdAt: nil)
    }

    private func timer(client: String?) -> PosaTimer {
        PosaTimer(id: "t-\(client ?? "free")", label: "6.3 · 20 vol", clientID: client, totalSeconds: 1800,
                  startedAt: now, pausedAt: nil, remainingSecondsWhenPaused: nil, createdBy: "u1")
    }

    @Test func clientsInPosaComeFirstThenTheMostRecent() {
        let earlier = client("a", last: now.addingTimeInterval(-3600))
        let later = client("b", last: now.addingTimeInterval(-600))
        let inPosa = client("c", last: nil)
        let yesterday = client("d", last: now.addingTimeInterval(-86_400))
        let list = TodaySummary.clientsOfToday([earlier, later, inPosa, yesterday], timers: [timer(client: "c"), timer(client: nil)], now: now, calendar: calendar)
        #expect(list.map(\.id) == ["c", "b", "a"], "Ieri non conta, il servizio libero senza cliente nemmeno")
    }

    @Test func weekStartsOnMondayAndMarksToday() {
        let week = TodaySummary.week(of: now, calendar: calendar)
        #expect(week.count == 7)
        #expect(calendar.component(.weekday, from: week[0].date) == 2, "Si parte dal lunedì")
        #expect(week.map(\.kind) == [.past, .past, .today, .future, .future, .future, .future])
    }

    @Test func servedThisWeekCountsOnlyThisWeek() {
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 9))
        let lastSunday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 18))
        let clients = [client("a", last: monday), client("b", last: lastSunday), client("c", last: nil), client("d", last: now)]
        #expect(TodaySummary.servedThisWeek(clients, now: now, calendar: calendar) == 2)
    }

    @Test func overtimeAndAlmostDone() {
        let t = timer(client: nil)
        #expect(t.overtime(at: now + 1000) == 0)
        #expect(t.overtime(at: now + 1930) == 130)
        #expect(!t.isAlmostDone(at: now + 1000))
        #expect(t.isAlmostDone(at: now + 1600))
        #expect(!t.isAlmostDone(at: now + 1800), "A zero è pronta, non quasi pronta")
        #expect(!t.paused(at: now + 1600).isAlmostDone(at: now + 1700), "In pausa non cambia colore")
    }
}
