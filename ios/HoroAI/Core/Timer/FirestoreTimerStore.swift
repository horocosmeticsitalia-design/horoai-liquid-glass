import FirebaseFirestore
import Foundation
import os

/// Timer su Firestore: `salons/{salonId}/timers`. Nei log solo codici di errore.
final class FirestoreTimerStore: TimerStore {
    private let db: Firestore

    init(db: Firestore = .firestore()) {
        self.db = db
    }

    private func timers(_ salonID: String) -> CollectionReference {
        db.collection("salons").document(salonID).collection("timers")
    }

    func observeTimers(
        salonID: String,
        onChange: @escaping @MainActor @Sendable (Result<[PosaTimer], DataError>) -> Void
    ) -> any ListenerToken {
        let registration = timers(salonID).limit(to: 50).addSnapshotListener { snapshot, error in
            let result: Result<[PosaTimer], DataError>
            if let error {
                result = .failure(FirestoreErrors.map(error))
            } else {
                result = .success(snapshot?.documents.compactMap(Self.timer) ?? [])
            }
            MainActor.assumeIsolated { onChange(result) }
        }
        return FirestoreListenerToken(registration)
    }

    func startTimer(
        label: String,
        seconds: Int,
        clientID: String?,
        startedAt: Date,
        salonID: String,
        createdBy uid: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    ) throws(DataError) -> String {
        guard let label = PosaTimer.normalizedLabel(label), PosaTimer.secondsRange.contains(seconds) else {
            throw .invalidData
        }
        let fields = Self.newTimerFields(label: label, seconds: seconds, clientID: clientID, startedAt: startedAt, createdBy: uid)
        let ref = timers(salonID).document()
        ref.setData(fields) { error in
            guard let error else { return }
            let mapped = FirestoreErrors.map(error)
            MainActor.assumeIsolated { onRejected(mapped) }
        }
        return ref.documentID
    }

    func update(
        _ timer: PosaTimer,
        salonID: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    ) {
        timers(salonID).document(timer.id).updateData([
            "totalSeconds": timer.totalSeconds,
            "startedAt": Timestamp(date: timer.startedAt),
            "pausedAt": timer.pausedAt.map { Timestamp(date: $0) as Any } ?? NSNull(),
            "remainingSeconds": timer.remainingSecondsWhenPaused.map { $0 as Any } ?? NSNull(),
        ]) { error in
            guard let error else { return }
            let mapped = FirestoreErrors.map(error)
            MainActor.assumeIsolated { onRejected(mapped) }
        }
    }

    func remove(
        timerID: String,
        salonID: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    ) {
        timers(salonID).document(timerID).delete { error in
            guard let error else { return }
            let mapped = FirestoreErrors.map(error)
            MainActor.assumeIsolated { onRejected(mapped) }
        }
    }

    /// Campi di un timer nuovo, come li accettano le regole.
    /// Li usa anche la formula, che avvia la posa insieme al servizio.
    static func newTimerFields(
        label: String,
        seconds: Int,
        clientID: String?,
        startedAt: Date,
        createdBy uid: String
    ) -> [String: Any] {
        var fields: [String: Any] = [
            "label": label,
            "totalSeconds": seconds,
            "startedAt": Timestamp(date: startedAt),
            "createdBy": uid,
            "createdAt": FieldValue.serverTimestamp(),
        ]
        if let clientID { fields["clientId"] = clientID }
        return fields
    }

    nonisolated private static func timer(_ document: QueryDocumentSnapshot) -> PosaTimer? {
        let data = document.data(with: .estimate)
        guard
            let label = data["label"] as? String,
            let totalSeconds = data["totalSeconds"] as? Int,
            let startedAt = (data["startedAt"] as? Timestamp)?.dateValue(),
            let createdBy = data["createdBy"] as? String
        else {
            Log.data.error("Timer illeggibile")
            return nil
        }
        return PosaTimer(
            id: document.documentID,
            label: label,
            clientID: data["clientId"] as? String,
            totalSeconds: totalSeconds,
            startedAt: startedAt,
            pausedAt: (data["pausedAt"] as? Timestamp)?.dateValue(),
            remainingSecondsWhenPaused: data["remainingSeconds"] as? Int,
            createdBy: createdBy
        )
    }
}
