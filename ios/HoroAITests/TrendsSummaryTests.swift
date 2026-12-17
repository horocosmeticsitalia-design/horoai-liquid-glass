import Foundation
import Testing
@testable import HoroAI

struct TrendsSummaryTests {
    private let calendar: Calendar = {
        var calendar = TodaySummary.italianCalendar
        calendar.timeZone = TimeZone(identifier: "Europe/Rome") ?? .gmt
        return calendar
    }()

    /// Mercoledì 16 dicembre 2026, ore 18.
    private var now: Date { day(16, hour: 18) }

    private func day(_ day: Int, month: Int = 12, hour: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)) ?? .distantPast
    }

    private func service(_ id: String, _ date: Date, client: String = "c1", tones: [String] = ["6.3"]) -> ServiceActivity {
        ServiceActivity(id: id, clientID: client, date: date, tones: tones)
    }

    @Test func startsFromTheEarlierBetweenWeekAndMonth() {
        #expect(TrendsSummary.since(now: now, calendar: calendar) == calendar.startOfDay(for: day(1)))
        // Martedì 1° dicembre 2026: la settimana parte da lunedì 30 novembre.
        #expect(TrendsSummary.since(now: day(1), calendar: calendar) == calendar.startOfDay(for: day(30, month: 11)))
    }

    @Test func weekBarsCountPerDayAndLeaveTheFutureEmpty() {
        let list = [service("a", day(14)), service("b", day(16, hour: 9)), service("c", day(16, hour: 11)), service("d", day(13))]
        let bars = TrendsSummary.bars(list, period: .week, now: now, calendar: calendar)
        #expect(bars.count == 7)
        #expect(bars.map(\.count) == [1, 0, 2, nil, nil, nil, nil], "Domenica 13 è della settimana prima")
        #expect(bars[2].isCurrent)
        #expect(bars[0].accessibilityLabel.hasSuffix("1 servizio"))
    }

    @Test func monthBarsFollowTheItalianWeeks() {
        let list = [service("a", day(1)), service("b", day(10)), service("c", day(16))]
        let bars = TrendsSummary.bars(list, period: .month, now: now, calendar: calendar)
        #expect(bars.map(\.label) == ["1–6", "7–13", "14–20", "21–27", "28–31"])
        #expect(bars.map(\.count) == [1, 1, 1, nil, nil])
        #expect(bars[2].isCurrent)
    }

    @Test func periodFiltersAndTopTonesCountEachServiceOnce() {
        let list = [
            service("a", day(14), tones: ["6.3", "6.0"]),
            service("b", day(15), client: "c2", tones: ["6.3", "6.3"]),
            service("c", day(2), tones: ["8.3"]),
        ]
        let week = TrendsSummary.services(list, in: .week, now: now, calendar: calendar)
        #expect(week.map(\.id) == ["a", "b"])
        #expect(TrendsSummary.services(list, in: .month, now: now, calendar: calendar).count == 3)
        let top = TrendsSummary.topTones(list)
        #expect(top.map(\.tone) == ["6.3", "6.0", "8.3"])
        #expect(top.first?.services == 2)
    }

    @Test func healthAverageSkipsClientsWithoutAnalysis() {
        func client(_ id: String, _ health: HairHealth?) -> Client {
            Client(id: id, firstName: id, lastName: "Prova", tone: "6.3", health: health,
                   consents: ClientConsents(data: true, photos: false), phone: nil, notes: nil,
                   lastServiceAt: nil, recall: false, createdAt: nil)
        }
        #expect(TrendsSummary.healthAverage([client("a", nil)]) == nil)
        let average = TrendsSummary.healthAverage([
            client("a", HairHealth(roots: 80, lengths: 70, ends: 60)),
            client("b", HairHealth(roots: 90, lengths: 60, ends: 41)),
            client("c", nil),
        ])
        #expect(average == TrendsSummary.HealthAverage(roots: 85, lengths: 65, ends: 51, clients: 2))
        #expect(average?.score == 67)
    }
}
