import SwiftUI

/// Le quattro sezioni della barra in basso. Horo AI non è una tab:
/// si apre dal pulsante rotondo accanto alla barra.
enum AppTab: CaseIterable, Hashable {
    case today
    case clients
    case trends
    case profile

    var title: LocalizedStringKey {
        switch self {
        case .today: "Oggi"
        case .clients: "Clienti"
        case .trends: "Andamento"
        case .profile: "Profilo"
        }
    }

    /// Icone a contorno, come nella grafica approvata.
    var systemImage: String {
        switch self {
        case .today: "house"
        case .clients: "person.2"
        case .trends: "chart.bar"
        case .profile: "person"
        }
    }
}
