import SwiftUI

/// Caratteri del design system. Si basano sugli stili di testo di iOS,
/// così seguono la dimensione scelta dall'utente (Dynamic Type).
enum HoroFont {
    /// Saluto in testa alla home.
    static let greeting = Font.system(.largeTitle, weight: .bold)
    /// Titoli di sezione.
    static let sectionTitle = Font.system(.title2, weight: .bold)
    /// Titolo dentro una card.
    static let cardTitle = Font.system(.title3, weight: .bold)
    /// Nome della cliente, voci di lista.
    static let rowTitle = Font.system(.body, weight: .semibold)
    /// Testo normale.
    static let body = Font.body
    /// Date e testo secondario.
    static let secondary = Font.subheadline
    /// Etichette di pulsanti.
    static let button = Font.system(.body, weight: .semibold)
    /// Tempi di posa, sempre con cifre tabulari.
    static let metric = Font.system(.title2, weight: .semibold).monospacedDigit()
}
