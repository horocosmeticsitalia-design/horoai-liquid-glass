import FirebaseFirestore
import Foundation
import os

extension Log {
    nonisolated static let data = Logger(subsystem: "com.horocosmetics.horoai", category: "data")
}

/// Schede clienti su Cloud Firestore: `salons/{salonId}/clients/{clientId}`.
/// Nei log finiscono solo codici di errore, mai nomi o contenuti delle schede.
final class FirestoreClientStore: ClientStore {
    private let db: Firestore

    init(db: Firestore = .firestore()) {
        self.db = db
    }

    private func clients(_ salonID: String) -> CollectionReference {
        db.collection("salons").document(salonID).collection("clients")
    }

    func observeClients(
        salonID: String,
        onChange: @escaping @MainActor @Sendable (Result<[Client], DataError>) -> Void
    ) -> any ListenerToken {
        let registration = clients(salonID).addSnapshotListener { snapshot, error in
            let result: Result<[Client], DataError>
            if let error {
                result = .failure(FirestoreErrors.map(error))
            } else {
                result = .success(snapshot?.documents.compactMap(Self.client) ?? [])
            }
            MainActor.assumeIsolated { onChange(result) }
        }
        return FirestoreListenerToken(registration)
    }

    func observeServices(
        clientID: String,
        salonID: String,
        onChange: @escaping @MainActor @Sendable (Result<[ServiceRecord], DataError>) -> Void
    ) -> any ListenerToken {
        let query = clients(salonID).document(clientID).collection("services")
            .order(by: "date", descending: true)
            .limit(to: 30)
        let registration = query.addSnapshotListener { snapshot, error in
            let result: Result<[ServiceRecord], DataError>
            if let error {
                result = .failure(FirestoreErrors.map(error))
            } else {
                result = .success(snapshot?.documents.compactMap(Self.service) ?? [])
            }
            MainActor.assumeIsolated { onChange(result) }
        }
        return FirestoreListenerToken(registration)
    }

    func observeSalonServices(
        salonID: String,
        since: Date,
        onChange: @escaping @MainActor @Sendable (Result<[ServiceActivity], DataError>) -> Void
    ) -> any ListenerToken {
        // Tutti i servizi del salone: le regole lasciano leggere solo quelli
        // con il salonId di un salone di cui si è membri.
        let query = db.collectionGroup("services")
            .whereField("salonId", isEqualTo: salonID)
            .whereField("date", isGreaterThanOrEqualTo: Timestamp(date: since))
            .order(by: "date")
            .limit(to: 500)
        let registration = query.addSnapshotListener { snapshot, error in
            let result: Result<[ServiceActivity], DataError>
            if let error {
                result = .failure(FirestoreErrors.map(error))
            } else {
                result = .success(snapshot?.documents.compactMap(Self.salonService) ?? [])
            }
            MainActor.assumeIsolated { onChange(result) }
        }
        return FirestoreListenerToken(registration)
    }

    func addClient(
        _ draft: ClientDraft,
        salonID: String,
        createdBy uid: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    ) throws(DataError) -> String {
        guard
            ClientValidation.problems(in: draft).isEmpty,
            HairTone.isValidCode(draft.tone),
            let name = ClientValidation.splitName(draft.fullName)
        else { throw .invalidData }

        var fields: [String: Any] = [
            "firstName": name.first,
            "lastName": name.last,
            "tone": draft.tone,
            "consents": [
                "data": true,
                "photos": draft.photoConsent,
                "updatedAt": FieldValue.serverTimestamp(),
            ],
            "recall": false,
            "createdBy": uid,
            "createdAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp(),
        ]
        let phone = ClientValidation.normalizedPhone(draft.phone)
        if !phone.isEmpty { fields["phone"] = phone }
        let notes = ClientValidation.normalizedNotes(draft.notes)
        if !notes.isEmpty { fields["notes"] = notes }

        let ref = clients(salonID).document()
        ref.setData(fields) { error in
            guard let error else { return }
            let mapped = FirestoreErrors.map(error)
            MainActor.assumeIsolated { onRejected(mapped) }
        }
        return ref.documentID
    }

    func setRecall(
        _ recall: Bool,
        clientID: String,
        salonID: String,
        onRejected: @escaping @MainActor @Sendable (DataError) -> Void
    ) {
        clients(salonID).document(clientID).updateData([
            "recall": recall,
            "updatedAt": FieldValue.serverTimestamp(),
        ]) { error in
            guard let error else { return }
            let mapped = FirestoreErrors.map(error)
            MainActor.assumeIsolated { onRejected(mapped) }
        }
    }

    func recordApplication(
        _ change: ApplicationChange,
        serviceID: String,
        clientID: String,
        salonID: String,
        by uid: String,
        onResult: @escaping @MainActor @Sendable (Result<Void, DataError>) -> Void
    ) {
        // Solo il campo `application` e la data di modifica: la formula prevista non si tocca
        // e le regole del database rifiutano qualsiasi altro cambiamento.
        var fields: [AnyHashable: Any] = ["updatedAt": FieldValue.serverTimestamp()]
        switch change {
        case .unchanged:
            // Tutto il campo insieme: un'eventuale variazione da completare si chiude qui.
            fields["application"] = [
                "status": FormulaApplication.Kind.unchanged.rawValue,
                "appliedBy": uid,
                "appliedAt": FieldValue.serverTimestamp(),
            ]
        case .modified(let colorGrams, let oxidantGrams, let reason):
            // Voce per voce: se la variante era da completare, chi l'ha salvata e quando restano com'erano.
            fields["application.status"] = FormulaApplication.Kind.modified.rawValue
            fields["application.colorGrams"] = colorGrams
            fields["application.oxidantGrams"] = oxidantGrams
            fields["application.reason"] = reason
            fields["application.appliedBy"] = uid
            fields["application.appliedAt"] = FieldValue.serverTimestamp()
        case .draft(let colorGrams, let oxidantGrams, let reason):
            var application: [String: Any] = [
                "status": FormulaApplication.Kind.draft.rawValue,
                "colorGrams": colorGrams,
                "oxidantGrams": oxidantGrams,
                "draftBy": uid,
                "draftAt": FieldValue.serverTimestamp(),
            ]
            if let reason { application["reason"] = reason }
            fields["application"] = application
        }
        clients(salonID).document(clientID).collection("services").document(serviceID).updateData(fields) { error in
            let result: Result<Void, DataError>
            if let error {
                Log.data.error("Applicazione della formula non salvata \((error as NSError).code, privacy: .public)")
                result = .failure(FirestoreErrors.map(error))
            } else {
                result = .success(())
            }
            MainActor.assumeIsolated { onResult(result) }
        }
    }

    // MARK: Lettura dei documenti

    nonisolated private static func client(_ document: QueryDocumentSnapshot) -> Client? {
        let data = document.data(with: .estimate)
        guard
            let firstName = data["firstName"] as? String,
            let lastName = data["lastName"] as? String,
            let tone = data["tone"] as? String,
            let consents = data["consents"] as? [String: Any]
        else {
            Log.data.error("Scheda cliente illeggibile")
            return nil
        }
        return Client(
            id: document.documentID,
            firstName: firstName,
            lastName: lastName,
            tone: tone,
            health: health(data["health"]),
            consents: ClientConsents(
                data: consents["data"] as? Bool ?? false,
                photos: consents["photos"] as? Bool ?? false
            ),
            phone: data["phone"] as? String,
            notes: data["notes"] as? String,
            lastServiceAt: (data["lastServiceAt"] as? Timestamp)?.dateValue(),
            recall: data["recall"] as? Bool ?? false,
            createdAt: (data["createdAt"] as? Timestamp)?.dateValue()
        )
    }

    nonisolated private static func health(_ value: Any?) -> HairHealth? {
        guard
            let map = value as? [String: Any],
            let roots = map["roots"] as? Int,
            let lengths = map["lengths"] as? Int,
            let ends = map["ends"] as? Int
        else { return nil }
        return HairHealth(roots: roots, lengths: lengths, ends: ends)
    }

    nonisolated private static func salonService(_ document: QueryDocumentSnapshot) -> ServiceActivity? {
        let data = document.data(with: .estimate)
        guard
            let clientID = document.reference.parent.parent?.documentID,
            let date = (data["date"] as? Timestamp)?.dateValue(),
            let formula = data["formula"] as? [String: Any]
        else { return nil }
        let tones = (formula["colors"] as? [Any] ?? []).compactMap { ($0 as? [String: Any])?["tone"] as? String }
        return ServiceActivity(id: document.documentID, clientID: clientID, date: date, tones: tones)
    }

    nonisolated private static func service(_ document: QueryDocumentSnapshot) -> ServiceRecord? {
        let data = document.data(with: .estimate)
        guard
            let typeValue = data["type"] as? String,
            let type = ServiceType(rawValue: typeValue),
            let date = (data["date"] as? Timestamp)?.dateValue(),
            let formula = data["formula"] as? [String: Any]
        else { return nil }
        // Grammi solo se il servizio li ha salvati: i servizi vecchi hanno il solo tono.
        var colors: [String] = []
        var colorGrams: [Int?] = []
        for item in formula["colors"] as? [Any] ?? [] {
            if let tone = item as? String {
                colors.append(tone)
                colorGrams.append(nil)
            } else if let portion = item as? [String: Any], let tone = portion["tone"] as? String {
                colors.append(tone)
                colorGrams.append(portion["grams"] as? Int)
            }
        }
        return ServiceRecord(
            id: document.documentID,
            type: type,
            date: date,
            colors: colors,
            colorGrams: colorGrams,
            oxidantVol: formula["oxidantVol"] as? Int ?? 0,
            oxidantGrams: formula["oxidantGrams"] as? Int,
            minutes: formula["minutes"] as? Int ?? 0,
            outcome: data["outcome"] as? String,
            notes: data["notes"] as? String,
            createdBy: data["createdBy"] as? String,
            application: application(data["application"])
        )
    }

    /// Com'è stata applicata la formula prevista. Nil se nessuno l'ha confermato
    /// o se lo stato non si riconosce: in quel caso la visita resta "non confermata".
    nonisolated private static func application(_ value: Any?) -> FormulaApplication? {
        guard
            let map = value as? [String: Any],
            let status = map["status"] as? String,
            let kind = FormulaApplication.Kind(rawValue: status)
        else { return nil }
        return FormulaApplication(
            kind: kind,
            colorGrams: (map["colorGrams"] as? [Any] ?? []).compactMap { $0 as? Int },
            oxidantGrams: map["oxidantGrams"] as? Int,
            reason: map["reason"] as? String,
            appliedBy: map["appliedBy"] as? String,
            appliedAt: (map["appliedAt"] as? Timestamp)?.dateValue(),
            draftBy: map["draftBy"] as? String,
            draftAt: (map["draftAt"] as? Timestamp)?.dateValue()
        )
    }
}
