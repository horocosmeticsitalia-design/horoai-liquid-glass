import Foundation
import Testing
@testable import HoroAI

struct PosaTimerTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func timer(total: Int = 1800) -> PosaTimer {
        PosaTimer(id: "t", label: "6.3 · 20 vol", clientID: nil, totalSeconds: total, startedAt: start,
                  pausedAt: nil, remainingSecondsWhenPaused: nil, createdBy: "u1")
    }

    @Test func countsDownAndStopsAtZero() {
        let t = timer()
        #expect(t.remaining(at: start) == 1800)
        #expect(t.remaining(at: start + 600) == 1200)
        #expect(t.remaining(at: start + 5000) == 0)
        #expect(t.isFinished(at: start + 1800))
        #expect(t.progress(at: start + 900) == 0.5)
    }

    @Test func pauseKeepsTheRemainingTimeAndResumeContinues() {
        let paused = timer().paused(at: start + 600)
        #expect(paused.isPaused)
        #expect(paused.remaining(at: start + 3000) == 1200, "In pausa il tempo non scorre")
        let resumed = paused.resumed(at: start + 3000)
        #expect(!resumed.isPaused)
        #expect(resumed.totalSeconds == 1800, "La durata resta nei limiti del server")
        #expect(resumed.remaining(at: start + 3000) == 1200)
        #expect(resumed.remaining(at: start + 3100) == 1100)
        #expect(resumed.endDate == start + 4200)
    }

    @Test func fiveMoreMinutes() throws {
        let running = try #require(timer().extended(at: start + 100))
        #expect(running.remaining(at: start + 100) == 2000)
        let paused = try #require(timer().paused(at: start + 600).extended(at: start + 700))
        #expect(paused.remaining(at: start + 900) == 1500)
        let finished = try #require(timer().extended(at: start + 4000))
        #expect(finished.remaining(at: start + 4000) == 300, "A posa finita si riparte da 5 minuti")
    }

    @Test func neverMoreThanTwoHours() {
        #expect(timer(total: 7000).extended(at: start) == nil)
        #expect(timer(total: 6900).extended(at: start)?.totalSeconds == 7200)
    }

    @Test func clockFormat() {
        #expect(PosaTimer.clock(0) == "0:00")
        #expect(PosaTimer.clock(725) == "12:05")
        #expect(PosaTimer.clock(3725) == "1:02:05")
    }

    @Test func labelLimits() {
        #expect(PosaTimer.normalizedLabel("  Servizio libero ") == "Servizio libero")
        #expect(PosaTimer.normalizedLabel(" ") == nil)
        #expect(PosaTimer.normalizedLabel(String(repeating: "a", count: 81)) == nil)
    }
}

struct TimersModelTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeModel(_ timers: [PosaTimer] = []) -> (TimersModel, FakeTimerStore, FakePosaNotifier) {
        let store = FakeTimerStore(timers: timers)
        let notifier = FakePosaNotifier()
        let model = TimersModel(store: store, notifier: notifier, salonID: "s1", uid: "u1")
        let fixedNow = now
        model.clock = { fixedNow }
        model.start()
        return (model, store, notifier)
    }

    private func timer(_ id: String, by uid: String = "u1", paused: Bool = false, total: Int = 1800) -> PosaTimer {
        PosaTimer(id: id, label: "6.3 · 20 vol", clientID: nil, totalSeconds: total, startedAt: now,
                  pausedAt: paused ? now : nil, remainingSecondsWhenPaused: paused ? 600 : nil, createdBy: uid)
    }

    @Test func startingAPosaShowsItAndSchedulesTheAlarm() async throws {
        let (model, _, notifier) = makeModel()
        try model.startPosa(label: "8.3 · 30 vol", minutes: 30, clientID: "giulia")
        #expect(model.timers.count == 1)
        #expect(model.timer(forClient: "giulia")?.totalSeconds == 1800)
        await model.syncAlarms()
        #expect(notifier.scheduled.values.first == now + 1800)
    }

    @Test func refusesDurationsTheServerWouldRefuse() {
        let (model, _, _) = makeModel()
        #expect(throws: DataError.invalidData) { try model.startPosa(label: "Servizio libero", minutes: 0, clientID: nil) }
        #expect(throws: DataError.invalidData) { try model.startPosa(label: "Servizio libero", minutes: 121, clientID: nil) }
    }

    @Test func alarmsOnlyForMyRunningTimers() {
        let (model, _, _) = makeModel([timer("mio"), timer("collega", by: "u2"), timer("pausa", paused: true), timer("finito", total: 60)])
        let alarms = model.alarms(at: now + 120)
        #expect(alarms.map(\.id) == ["mio"])
        #expect(alarms.first?.body == "6.3 · 20 vol", "Sulla notifica solo dati tecnici")
    }

    @Test func pausingRemovesTheAlarm() async throws {
        let (model, _, notifier) = makeModel([timer("t1")])
        await model.syncAlarms()
        #expect(notifier.scheduled.keys.contains("t1"))
        let current = try #require(model.timers.first)
        model.pause(current)
        await model.syncAlarms()
        #expect(notifier.scheduled.isEmpty)
        #expect(model.timers.first?.isPaused == true)
    }

    @Test func runningTimersComeFirst() {
        let (model, _, _) = makeModel([timer("pausa", paused: true), timer("lungo", total: 3000), timer("corto", total: 600)])
        #expect(model.sortedTimers(at: now).map(\.id) == ["corto", "lungo", "pausa"])
    }

    @Test func finishingRemovesTheTimer() throws {
        let (model, _, _) = makeModel([timer("t1")])
        model.finish(try #require(model.timers.first))
        #expect(model.timers.isEmpty)
    }

    @Test func twoHourLimitIsExplained() throws {
        let (model, _, _) = makeModel([timer("t1", total: 7100)])
        var shown: Toast?
        model.notify = { shown = $0 }
        model.addFiveMinutes(try #require(model.timers.first))
        #expect(shown?.text == "Una posa può durare al massimo due ore.")
        #expect(model.timers.first?.totalSeconds == 7100)
    }
}
