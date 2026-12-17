import Foundation

/// Controlli del modulo "Nuovo cliente". Sono gli stessi delle regole del database:
/// l'app avvisa subito, il server rifiuta comunque ciò che non va.
enum ClientValidation {
    static let maxNameLength = 60
    static let maxNotesLength = 1000

    /// "  laura   bruno " → ("Laura", "Bruno"). Serve almeno un nome e un cognome.
    static func splitName(_ fullName: String) -> (first: String, last: String)? {
        let words = fullName.split(whereSeparator: \.isWhitespace).map(String.init)
        guard words.count >= 2 else { return nil }
        let first = words[0]
        let last = words.dropFirst().joined(separator: " ")
        guard first.count <= maxNameLength, last.count <= maxNameLength else { return nil }
        return (first, last)
    }

    /// Telefono facoltativo: vuoto va bene, altrimenti "+39 333 1234567".
    static func normalizedPhone(_ phone: String) -> String {
        phone.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static func isValidPhone(_ phone: String) -> Bool {
        let value = normalizedPhone(phone)
        if value.isEmpty { return true }
        return value.wholeMatch(of: /\+?[0-9 ]{6,20}/) != nil
    }

    static func normalizedNotes(_ notes: String) -> String {
        notes.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isValidNotes(_ notes: String) -> Bool {
        normalizedNotes(notes).count <= maxNotesLength
    }

    enum Problem: Equatable {
        case name
        case phone
        case notes
        case dataConsent
    }

    static func problems(in draft: ClientDraft) -> [Problem] {
        var problems: [Problem] = []
        if splitName(draft.fullName) == nil { problems.append(.name) }
        if !isValidPhone(draft.phone) { problems.append(.phone) }
        if !isValidNotes(draft.notes) { problems.append(.notes) }
        if !draft.dataConsent { problems.append(.dataConsent) }
        return problems
    }
}
