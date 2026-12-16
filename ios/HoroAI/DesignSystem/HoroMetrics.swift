import CoreGraphics

/// Spaziature del design system, in punti.
enum HoroSpacing {
    static let xxs: CGFloat = 2
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let screen: CGFloat = 20
    static let section: CGFloat = 28
}

/// Raggi degli angoli, in punti.
enum HoroRadius {
    static let hero: CGFloat = 32
    static let card: CGFloat = 28
    static let list: CGFloat = 26
    static let tile: CGFloat = 22
    static let tip: CGFloat = 18
}

/// Misure fisse, in punti.
enum HoroSize {
    /// Area minima di ogni elemento toccabile.
    static let touchMin: CGFloat = 44
    /// Altezza dei pulsanti azione.
    static let control: CGFloat = 56
    static let avatar: CGFloat = 44
}
