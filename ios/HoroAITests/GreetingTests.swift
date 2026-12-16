import Testing
@testable import HoroAI

struct GreetingTests {
    @Test(arguments: [5, 8, 12])
    func morning(hour: Int) {
        #expect(Greeting(hour: hour) == .morning)
    }

    @Test(arguments: [13, 15, 17])
    func afternoon(hour: Int) {
        #expect(Greeting(hour: hour) == .afternoon)
    }

    @Test(arguments: [18, 22, 0, 4])
    func evening(hour: Int) {
        #expect(Greeting(hour: hour) == .evening)
    }
}
