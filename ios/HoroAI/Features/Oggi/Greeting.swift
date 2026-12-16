import SwiftUI

/// Saluto della home in base all'ora del giorno.
enum Greeting: Equatable {
    case morning
    case afternoon
    case evening

    init(hour: Int) {
        switch hour {
        case 5..<13: self = .morning
        case 13..<18: self = .afternoon
        default: self = .evening
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .morning: "Buongiorno"
        case .afternoon: "Buon pomeriggio"
        case .evening: "Buonasera"
        }
    }
}
