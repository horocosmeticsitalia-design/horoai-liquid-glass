import CoreText
import SwiftUI
import UIKit

/// Caratteri del design system: Inter Tight per titoli e numeri, Inter per il testo.
/// Ogni stile segue la dimensione del testo scelta dall'utente (Dynamic Type)
/// partendo dalla misura della grafica approvata.
enum HoroFont {
    // MARK: Titoli e numeri (Inter Tight)

    /// Saluto in testa alla home. 32 pt.
    static let greeting = Font.custom(Tight.bold, size: 32, relativeTo: .largeTitle)
    /// Punteggio di salute al centro del gauge. 46 pt.
    static let score = Font.custom(Tight.bold, size: 46, relativeTo: .largeTitle)
    /// Tempi di posa, sempre con cifre tabulari. 24 pt.
    static let metric = Font.custom(Tight.semibold, size: 24, relativeTo: .title2).monospacedDigit()
    /// Tempo grande in "Tutti i timer". 30 pt, cifre tabulari.
    static let timerLarge = Font.custom(Tight.semibold, size: 30, relativeTo: .title).monospacedDigit()
    /// Nome nella scheda cliente. 28 pt.
    static let pageTitle = Font.custom(Tight.bold, size: 28, relativeTo: .title)
    /// Iniziali nell'avatar grande. 30 pt.
    static let avatarLarge = Font.custom(Sans.semibold, size: 30, relativeTo: .title)
    /// Titoli di sezione. 21 pt.
    static let sectionTitle = Font.custom(Tight.bold, size: 21, relativeTo: .title2)
    /// Titolo dentro una card. 18 pt.
    static let cardTitle = Font.custom(Tight.bold, size: 18, relativeTo: .title3)
    /// Percentuali della legenda delle zone. 18 pt.
    static let zoneValue = Font.custom(Tight.semibold, size: 18, relativeTo: .title3)
    /// Valore al centro degli anelli piccoli. 16 pt.
    static let ringValue = Font.custom(Tight.bold, size: 16, relativeTo: .headline)

    // MARK: Testo (Inter)

    /// Nome della cliente, titoli di riga. 17 pt.
    static let rowTitle = Font.custom(Sans.semibold, size: 17, relativeTo: .body)
    /// Nome nelle righe delle liste. 16 pt.
    static let listTitle = Font.custom(Sans.semibold, size: 16, relativeTo: .body)
    /// Campi dei moduli. 17 pt.
    static let input = Font.custom(Sans.regular, size: 17, relativeTo: .body)
    /// Pulsanti. 16 pt.
    static let button = Font.custom(Sans.semibold, size: 16, relativeTo: .body)
    /// Data in testata e link di sezione. 15 pt.
    static let body = Font.custom(Sans.medium, size: 15, relativeTo: .subheadline)
    /// Testi nelle card, consigli, righe secondarie. 14 pt.
    static let bodySmall = Font.custom(Sans.regular, size: 14, relativeTo: .subheadline)
    /// Testo breve in evidenza. 14 pt.
    static let bodyStrong = Font.custom(Sans.semibold, size: 14, relativeTo: .subheadline)
    /// Etichette della legenda. 13 pt.
    static let caption = Font.custom(Sans.regular, size: 13, relativeTo: .footnote)
    /// Giorni della settimana e stati brevi. 12 pt.
    static let label = Font.custom(Sans.semibold, size: 12, relativeTo: .caption)
    /// Etichette della barra in basso. 11 pt, più marcata per la voce attiva.
    static func tabLabel(selected: Bool) -> Font {
        Font.custom(selected ? Sans.semibold : Sans.medium, size: 11, relativeTo: .caption2)
    }

    /// Spaziatura tra le lettere dei titoli, in punti (dalla grafica, in em).
    enum Tracking {
        static let greeting: CGFloat = -0.64
        static let score: CGFloat = -1.38
        static let metric: CGFloat = -0.48
        static let sectionTitle: CGFloat = -0.21
        static let pageTitle: CGFloat = -0.56
        static let eyebrow: CGFloat = 0.72
    }

    /// Nomi PostScript dei file in `Resources/Fonts`.
    enum Tight {
        static let medium = "InterTight-Medium"
        static let semibold = "InterTight-SemiBold"
        static let bold = "InterTight-Bold"
    }

    enum Sans {
        static let regular = "Inter-Regular"
        static let medium = "Inter-Medium"
        static let semibold = "Inter-SemiBold"
        static let bold = "Inter-Bold"
    }

    /// Registra i font inclusi nell'app. Va chiamato una volta all'avvio.
    static func registerBundledFonts(in bundle: Bundle = .main) {
        let urls = bundle.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    /// Titoli delle barre di navigazione in Inter Tight, come nella grafica.
    static func applyNavigationBarStyle() {
        guard
            let large = UIFont(name: Tight.bold, size: 32),
            let inline = UIFont(name: Tight.bold, size: 17)
        else { return }
        let ink = UIColor(HoroColor.ink)
        let appearance = UINavigationBar.appearance()
        appearance.largeTitleTextAttributes = [
            .font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: large),
            .foregroundColor: ink,
            .kern: Tracking.greeting,
        ]
        appearance.titleTextAttributes = [
            .font: UIFontMetrics(forTextStyle: .headline).scaledFont(for: inline),
            .foregroundColor: ink,
        ]
    }
}
