import Foundation
import Testing
@testable import HoroAI

@MainActor
struct AppLockTests {
    final class Clock {
        var now = Date(timeIntervalSince1970: 1_000_000)
    }

    private func makeLock(_ results: [DeviceUnlockResult] = [.unlocked], clock: Clock = Clock(), locked: Bool = true) -> AppLock {
        AppLock(authenticator: FakeDeviceAuthenticator(results: results), startsLocked: locked, now: { clock.now })
    }

    @Test func appStartsLockedAndOpensWithFaceID() async {
        let lock = makeLock()
        #expect(lock.isLocked)
        #expect(lock.kind == .faceID)
        await lock.unlock()
        #expect(!lock.isLocked)
    }

    @Test func cancellingKeepsTheAppLocked() async {
        let lock = makeLock([.cancelled])
        await lock.unlock()
        #expect(lock.isLocked)
        #expect(lock.message == nil)
    }

    @Test func withoutPasscodeTheAppStaysLockedAndExplainsWhy() async {
        let lock = makeLock([.unavailable])
        await lock.unlock()
        #expect(lock.isLocked)
        #expect(lock.message?.contains("codice") == true)
    }

    @Test func shortTripsOutsideDoNotLock() {
        let clock = Clock()
        let lock = makeLock(clock: clock, locked: false)
        lock.didEnterBackground()
        clock.now += 59
        lock.didBecomeActive()
        #expect(!lock.isLocked)
    }

    @Test func aMinuteOutsideLocksAgain() {
        let clock = Clock()
        let lock = makeLock(clock: clock, locked: false)
        lock.didEnterBackground()
        clock.now += 60
        lock.didBecomeActive()
        #expect(lock.isLocked)
        #expect(lock.lockCount == 1)
    }

    @Test func faceIDPromptDoesNotCountAsLeaving() {
        let clock = Clock()
        let lock = makeLock(clock: clock, locked: false)
        // Il riquadro di Face ID rende l'app solo inattiva: senza background non si blocca.
        clock.now += 600
        lock.didBecomeActive()
        #expect(!lock.isLocked)
    }

    @Test func signingInWithPasswordUnlocks() {
        let lock = makeLock()
        lock.unlockAfterSignIn()
        #expect(!lock.isLocked)
    }
}
