import Foundation

/// Controlli sui campi dei moduli di accesso.
/// Sono un aiuto per chi scrive: la protezione vera la fa il server
/// (regole della password di Firebase e regole del database).
enum AccountValidation {
    static let nameMaxLength = 60
    static let salonNameMaxLength = 80
    static let passwordMinLength = 8
    static let passwordMaxLength = 4096

    static func normalizedEmail(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func isValidEmail(_ email: String) -> Bool {
        let value = normalizedEmail(email)
        guard value.count <= 254 else { return false }
        return value.wholeMatch(of: /[^\s@]+@[^\s@]+\.[^\s@]{2,}/) != nil
    }

    /// Stesse regole impostate nella console Firebase:
    /// almeno 8 caratteri, una lettera minuscola e un numero.
    static func isValidPassword(_ password: String) -> Bool {
        password.count >= passwordMinLength
            && password.count <= passwordMaxLength
            && password.contains(where: \.isLowercase)
            && password.contains(where: \.isNumber)
    }

    static func normalizedName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isValidName(_ name: String) -> Bool {
        let value = normalizedName(name)
        return !value.isEmpty && value.count <= nameMaxLength
    }

    static func isValidSalonName(_ name: String) -> Bool {
        let value = normalizedName(name)
        return !value.isEmpty && value.count <= salonNameMaxLength
    }
}
