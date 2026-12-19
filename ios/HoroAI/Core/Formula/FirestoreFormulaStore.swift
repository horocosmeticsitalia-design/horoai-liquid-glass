import FirebaseFirestore
import Foundation
import os

/// Ricette (`salons/{salonId}/recipes`) e servizi (`.../clients/{clientId}/services`) su Firestore.
/// Nei log finiscono solo codici di errore.
final class FirestoreFormulaStore: FormulaStore {
    private let db: Firestore

    init(db: Firestore = .firestore()) {
        self.db = db
    }

    private func salon(_ salonID: String) -> DocumentReference {
        db.collection("salons").document(salonID)
    }

    func observeRecipes(
        salonID: String,
        onChange: @escaping @MainActor @Sendable (Result<[Recipe], DataError>) -> Void
    ) -> any ListenerToken {
        let query = salon(salonID).collection("recipes").order(by: "name").limit(to: 60)
        let registration = query.addSnapshotListener { snapshot, error in
            let result: Result<[Recipe], DataError>
            if let error {
                result = .failure(FirestoreErrors.map(error))
            } else {
                result = .success(snapshot?.documents.compactMap(Self.recipe) ?? [])
            }
            MainActor.assumeIsolated { onChange(result) }
        }
        return FirestoreListenerToken(registration)
    }

    func addRecipe(
        name: String,
        formula: Formula,
        salonID: String,
        createdBy uid: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    ) throws(DataError) -> String {
        guard let name = Recipe.normalizedName(name), formula.isValid else { throw .invalidData }
        let ref = salon(salonID).collection("recipes").document()
        ref.setData([
            "name": name,
            "formula": Self.encode(formula),
            "createdBy": uid,
            "createdAt": FieldValue.serverTimestamp(),
        ]) { error in
            guard let error else { return }
            let mapped = FirestoreErrors.map(error)
            MainActor.assumeIsolated { onRejected(mapped) }
        }
        return ref.documentID
    }

    func recordServiceAndStartPosa(
        _ formula: Formula,
        type: ServiceType,
        clientID: String,
        posa: PosaStart,
        ids: PosaRecordIDs,
        salonID: String,
        createdBy uid: String,
        onResult: @escaping @MainActor @Sendable (Result<Void, DataError>) -> Void
    ) throws(DataError) {
        guard
            formula.isValid,
            ids.areValid,
            let label = PosaTimer.normalizedLabel(posa.label),
            PosaTimer.secondsRange.contains(posa.seconds)
        else { throw .invalidData }
        let client = salon(salonID).collection("clients").document(clientID)
        let batch = db.batch()
        batch.setData([
            "type": type.rawValue,
            "salonId": salonID,
            "date": FieldValue.serverTimestamp(),
            "formula": Self.encode(formula),
            "createdBy": uid,
            "createdAt": FieldValue.serverTimestamp(),
        ], forDocument: client.collection("services").document(ids.serviceID))
        // Il tono della scheda resta com'è: all'avvio il risultato non è ancora confermato.
        batch.updateData([
            "lastServiceAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp(),
        ], forDocument: client)
        batch.setData(
            FirestoreTimerStore.newTimerFields(
                label: label, seconds: posa.seconds, clientID: clientID, startedAt: posa.startedAt, createdBy: uid
            ),
            forDocument: salon(salonID).collection("timers").document(ids.timerID)
        )
        batch.commit { error in
            let result: Result<Void, DataError> = error.map { .failure(FirestoreErrors.map($0)) } ?? .success(())
            MainActor.assumeIsolated { onResult(result) }
        }
    }

    // MARK: Conversione

    nonisolated static func encode(_ formula: Formula) -> [String: Any] {
        [
            "colors": formula.colors.map { ["tone": $0.tone, "grams": $0.grams] },
            "oxidantVol": formula.oxidantVol,
            "oxidantGrams": formula.oxidantGrams,
            "minutes": formula.minutes,
        ]
    }

    nonisolated static func decode(_ value: Any?) -> Formula? {
        guard
            let map = value as? [String: Any],
            let items = map["colors"] as? [Any],
            let oxidantVol = map["oxidantVol"] as? Int,
            let oxidantGrams = map["oxidantGrams"] as? Int,
            let minutes = map["minutes"] as? Int
        else { return nil }
        let colors = items.compactMap { item -> ColorPortion? in
            guard
                let color = item as? [String: Any],
                let tone = color["tone"] as? String,
                let grams = color["grams"] as? Int
            else { return nil }
            return ColorPortion(tone: tone, grams: grams)
        }
        guard !colors.isEmpty else { return nil }
        return Formula(colors: colors, oxidantVol: oxidantVol, oxidantGrams: oxidantGrams, minutes: minutes)
    }

    nonisolated private static func recipe(_ document: QueryDocumentSnapshot) -> Recipe? {
        let data = document.data(with: .estimate)
        guard let name = data["name"] as? String, let formula = decode(data["formula"]) else {
            Log.data.error("Ricetta illeggibile")
            return nil
        }
        return Recipe(
            id: document.documentID,
            name: name,
            formula: formula,
            notes: data["notes"] as? String,
            createdAt: (data["createdAt"] as? Timestamp)?.dateValue()
        )
    }
}
