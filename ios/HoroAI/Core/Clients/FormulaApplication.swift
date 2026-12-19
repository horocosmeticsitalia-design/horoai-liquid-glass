import Foundation

/// Com'è stata applicata davvero la formula prevista (A1) di una visita.
///
/// La formula prevista resta nel servizio così com'era e non si modifica mai.
/// Qui si aggiunge solo ciò che è stato confermato dopo, da chi e quando:
/// - A1 usata senza modifiche;
/// - una variante (A2) con le quantità usate davvero e il motivo;
/// - una variante iniziata e ancora da completare.
/// Una visita ha al massimo una variante, nello stesso documento del servizio:
/// così in Andamento la visita conta una volta sola.
struct FormulaApplication: Equatable, Sendable {
    /// Valori salvati nel database, nel campo `application.status`.
    enum Kind: String, Sendable {
        /// A1 usata senza modifiche.
        case unchanged
        /// A2 confermata: quantità diverse dalla prevista, con il motivo. Definitiva.
        case modified
        /// A2 iniziata e non ancora confermata.
        case draft
    }

    var kind: Kind
    /// Grammi usati per ogni colore, nello stesso ordine della formula prevista. Vuoto per A1 invariata.
    var colorGrams: [Int] = []
    /// Grammi di ossidante usati, per la variante.
    var oxidantGrams: Int?
    /// Perché le quantità sono cambiate. Obbligatorio per confermare la variante.
    var reason: String?
    /// Chi ha confermato l'applicazione e quando, con l'ora del server: mai retrodatata.
    var appliedBy: String?
    var appliedAt: Date?
    /// Chi ha salvato la variazione da completare e quando, se è passata da lì.
    var draftBy: String?
    var draftAt: Date?
}

/// I quattro stati che lo storico distingue, oltre alla formula prevista.
enum ApplicationStatus: Equatable, Sendable {
    /// Nessuna conferma: i servizi nuovi finché qualcuno non conferma, e tutti i servizi vecchi.
    case notConfirmed
    /// A1 usata senza modifiche.
    case applied
    /// A2 confermata.
    case modified
    /// A2 iniziata e da completare.
    case toComplete

    var title: String {
        switch self {
        case .notConfirmed: String(localized: "Applicazione non confermata")
        case .applied: String(localized: "Formula applicata")
        case .modified: String(localized: "Formula modificata")
        case .toComplete: String(localized: "Variazione da completare")
        }
    }
}

/// Una registrazione dell'applicazione, come parte verso il server.
enum ApplicationChange: Equatable, Sendable {
    /// A1 usata così com'era.
    case unchanged
    /// Variante confermata: grammi usati davvero e motivo.
    case modified(colorGrams: [Int], oxidantGrams: Int, reason: String)
    /// Variante da completare dopo: grammi usati e, se c'è già, il motivo.
    case draft(colorGrams: [Int], oxidantGrams: Int, reason: String?)
}

/// Com'è finita una registrazione.
enum ApplicationSaveOutcome: Equatable, Sendable {
    /// Il server ha confermato.
    case saved
    /// Il server non ha ancora risposto: la registrazione è sul telefono e parte da sola.
    case pending
}

/// Differenze di quantità tra la formula prevista e quella usata davvero.
/// Cambiano solo i grammi: toni, volumi dell'ossidante e tempi restano quelli previsti.
struct FormulaVariation: Equatable, Sendable {
    struct Component: Equatable, Sendable, Identifiable {
        enum Kind: Equatable, Hashable, Sendable {
            /// Un colore, con la sua posizione nella formula.
            case color(index: Int, tone: String)
            /// L'ossidante, con i suoi volumi.
            case oxidant(volumes: Int)
        }

        let kind: Kind
        let planned: Int
        let applied: Int

        var id: Kind { kind }
        var difference: Int { applied - planned }
        var isChanged: Bool { difference != 0 }

        /// "6.0", oppure "Ossidante 20 vol".
        var name: String {
            switch kind {
            case .color(_, let tone): tone
            case .oxidant(let volumes): String(localized: "Ossidante \(volumes) vol")
            }
        }

        /// "6.0 +10 g".
        var changeText: String { "\(name) \(FormulaVariation.signedGrams(difference))" }
    }

    /// Tutti i componenti, cambiati e no, nell'ordine della formula: prima i colori, poi l'ossidante.
    let components: [Component]

    init(planned: Formula, colorGrams: [Int], oxidantGrams: Int) {
        var list = zip(planned.colors.indices, zip(planned.colors, colorGrams)).map { index, pair in
            Component(kind: .color(index: index, tone: pair.0.tone), planned: pair.0.grams, applied: pair.1)
        }
        list.append(Component(kind: .oxidant(volumes: planned.oxidantVol), planned: planned.oxidantGrams, applied: oxidantGrams))
        components = list
    }

    /// Solo i componenti con una quantità diversa dalla prevista.
    var changes: [Component] { components.filter(\.isChanged) }

    var isEmpty: Bool { changes.isEmpty }

    /// "6.0 +10 g · Ossidante 20 vol +15 g".
    var summary: String { changes.map(\.changeText).joined(separator: " · ") }

    /// "+10 g", "−5 g", "0 g".
    static func signedGrams(_ grams: Int) -> String {
        switch grams {
        case 1...: "+\(grams) g"
        case ..<0: "−\(-grams) g"
        default: "0 g"
        }
    }

    /// Per VoiceOver: "10 grammi in più", "5 grammi in meno", "come previsto".
    static func spokenDifference(_ grams: Int) -> String {
        switch grams {
        case 1...: String(localized: "\(grams) grammi in più")
        case ..<0: String(localized: "\(-grams) grammi in meno")
        default: String(localized: "come previsto")
        }
    }
}

/// Le stesse condizioni delle regole del database, controllate sul telefono prima di scrivere:
/// così l'app non mostra azioni che il server rifiuterebbe. La protezione vera resta il server.
enum ApplicationRules {
    /// Lunghezza massima del motivo, come nelle regole.
    static let reasonMaxLength = 300

    /// Motivo senza spazi ai bordi. Nil se resta vuoto.
    static func normalizedReason(_ text: String) -> String? {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? nil : clean
    }

    /// Le regole contano i caratteri uno per uno: qui si conta allo stesso modo.
    static func isValidReasonLength(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).unicodeScalars.count <= reasonMaxLength
    }

    /// Una variante valida: un valore per ogni colore della prevista, grammi nei limiti
    /// di una formula, almeno una quantità diversa. Uguale alla prevista non è una variante.
    static func isValidVariant(of planned: Formula, colorGrams: [Int], oxidantGrams: Int) -> Bool {
        colorGrams.count == planned.colors.count
            && colorGrams.allSatisfy { Formula.gramsRange.contains($0) }
            && Formula.oxidantGramsRange.contains(oxidantGrams)
            && !FormulaVariation(planned: planned, colorGrams: colorGrams, oxidantGrams: oxidantGrams).isEmpty
    }

    /// Vero se la registrazione può partire verso il server.
    static func isValid(_ change: ApplicationChange, for planned: Formula) -> Bool {
        switch change {
        case .unchanged:
            true
        case .modified(let colorGrams, let oxidantGrams, let reason):
            isValidVariant(of: planned, colorGrams: colorGrams, oxidantGrams: oxidantGrams)
                && normalizedReason(reason) == reason
                && isValidReasonLength(reason)
        case .draft(let colorGrams, let oxidantGrams, let reason):
            isValidVariant(of: planned, colorGrams: colorGrams, oxidantGrams: oxidantGrams)
                && reason.map { normalizedReason($0) == $0 && isValidReasonLength($0) } ?? true
        }
    }

    /// Si può ancora registrare com'è andata: nessuna conferma, oppure una variazione
    /// da completare che spetta a chi l'ha salvata o al titolare. Le conferme sono definitive.
    /// Senza i grammi della formula prevista non si registra niente: non si inventa un punto di partenza.
    static func canRecord(on service: ServiceRecord, uid: String?, isOwner: Bool) -> Bool {
        guard let uid, service.plannedFormula != nil else { return false }
        switch service.application?.kind {
        case nil: return true
        case .draft: return service.application?.draftBy == uid || isOwner
        case .unchanged, .modified: return false
        }
    }
}

extension ServiceRecord {
    var applicationStatus: ApplicationStatus {
        switch application?.kind {
        case nil: .notConfirmed
        case .unchanged: .applied
        case .modified: .modified
        case .draft: .toComplete
        }
    }

    /// La formula prevista (A1) con tutti i grammi. Nil per i servizi registrati senza grammi:
    /// senza un punto di partenza certo non si registra una variante.
    var plannedFormula: Formula? {
        guard !colors.isEmpty, colorGrams.count == colors.count, let oxidantGrams else { return nil }
        var portions: [ColorPortion] = []
        for (tone, grams) in zip(colors, colorGrams) {
            guard let grams else { return nil }
            portions.append(ColorPortion(tone: tone, grams: grams))
        }
        return Formula(colors: portions, oxidantVol: oxidantVol, oxidantGrams: oxidantGrams, minutes: minutes)
    }

    /// La formula usata davvero nella variante (confermata o da completare): toni, volumi
    /// e tempi della prevista, con i grammi registrati. Nil se non c'è una variante.
    var appliedFormula: Formula? {
        guard
            let application,
            application.kind != .unchanged,
            var formula = plannedFormula,
            let oxidantGrams = application.oxidantGrams,
            application.colorGrams.count == formula.colors.count
        else { return nil }
        formula.colors = zip(formula.colors, application.colorGrams).map { ColorPortion(tone: $0.tone, grams: $1) }
        formula.oxidantGrams = oxidantGrams
        return formula
    }

    /// La riga dello storico: la formula usata davvero quando la variante è confermata,
    /// altrimenti la prevista. La prevista resta comunque nel dettaglio della visita.
    var historySummary: String {
        guard application?.kind == .modified, let applied = appliedFormula else { return formulaSummary }
        var copy = self
        copy.colorGrams = applied.colors.map(\.grams)
        copy.oxidantGrams = applied.oxidantGrams
        return copy.formulaSummary
    }

    /// Le quantità della variante (confermata o da completare) confrontate con la prevista.
    var variation: FormulaVariation? {
        guard
            let application,
            application.kind != .unchanged,
            let planned = plannedFormula,
            let oxidantGrams = application.oxidantGrams,
            application.colorGrams.count == planned.colors.count
        else { return nil }
        return FormulaVariation(planned: planned, colorGrams: application.colorGrams, oxidantGrams: oxidantGrams)
    }

    /// Vero se la conferma è arrivata in un giorno diverso da quello della visita:
    /// è stata documentata dopo il lavoro e lo storico lo dice.
    func isConfirmedAfterVisit(calendar: Calendar = .current) -> Bool {
        guard let appliedAt = application?.appliedAt else { return false }
        return !calendar.isDate(appliedAt, inSameDayAs: date)
    }
}
