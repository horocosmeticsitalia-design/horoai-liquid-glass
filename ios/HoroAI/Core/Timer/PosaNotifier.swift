import Foundation
import UserNotifications

/// Notifica "posa finita" da programmare sul telefono.
struct PosaAlarm: Equatable, Sendable {
    let id: String
    let fireDate: Date
    /// Solo dati tecnici: niente nome della cliente sulla schermata bloccata.
    let body: String
}

/// Programma e toglie le notifiche di fine posa.
protocol PosaNotifying: AnyObject {
    /// Chiede il permesso la prima volta che serve. Vero se le notifiche sono attive.
    func requestPermissionIfNeeded() async -> Bool
    /// Lascia programmate esattamente queste notifiche di posa, togliendo le altre.
    func sync(_ alarms: [PosaAlarm]) async
}

/// Notifiche locali di iOS: partono anche ad app chiusa, senza passare da un server.
final class LocalPosaNotifier: PosaNotifying {
    private static let prefix = "posa-"

    func requestPermissionIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        @unknown default:
            return false
        }
    }

    func sync(_ alarms: [PosaAlarm]) async {
        let center = UNUserNotificationCenter.current()
        let wanted = Set(alarms.map { Self.prefix + $0.id })
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        let stale = pending.filter { $0.hasPrefix(Self.prefix) && !wanted.contains($0) }
        center.removePendingNotificationRequests(withIdentifiers: stale)

        for alarm in alarms {
            let interval = alarm.fireDate.timeIntervalSinceNow
            guard interval > 0.5 else { continue }
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Posa finita")
            content.body = alarm.body
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            // Con lo stesso codice la notifica viene sostituita, non duplicata.
            let request = UNNotificationRequest(identifier: Self.prefix + alarm.id, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }
}

/// Mostra la notifica anche con l'app aperta, come un timer da cucina.
final class PosaNotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
