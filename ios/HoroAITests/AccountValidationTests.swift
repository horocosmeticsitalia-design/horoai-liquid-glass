import Testing
@testable import HoroAI

struct AccountValidationTests {
    @Test(arguments: ["giulia@salone.it", "  Giulia@Salone.IT ", "a.b+c@example.co"])
    func validEmails(email: String) {
        #expect(AccountValidation.isValidEmail(email))
    }

    @Test(arguments: ["", "giulia", "giulia@", "@salone.it", "giulia@salone", "giu lia@salone.it"])
    func invalidEmails(email: String) {
        #expect(!AccountValidation.isValidEmail(email))
    }

    @Test func emailIsNormalized() {
        #expect(AccountValidation.normalizedEmail("  Giulia@Salone.IT ") == "giulia@salone.it")
    }

    @Test(arguments: ["colore12", "abcdefg1", "Tinta2026"])
    func validPasswords(password: String) {
        #expect(AccountValidation.isValidPassword(password))
    }

    @Test(arguments: ["", "abc1", "abcdefgh", "12345678", "ABCDEFG1"])
    func invalidPasswords(password: String) {
        #expect(!AccountValidation.isValidPassword(password))
    }

    @Test func namesAreTrimmedAndLimited() {
        #expect(AccountValidation.isValidName(" Giulia "))
        #expect(!AccountValidation.isValidName("   "))
        #expect(!AccountValidation.isValidName(String(repeating: "a", count: 61)))
        #expect(AccountValidation.isValidSalonName(String(repeating: "a", count: 80)))
        #expect(!AccountValidation.isValidSalonName(String(repeating: "a", count: 81)))
    }
}
