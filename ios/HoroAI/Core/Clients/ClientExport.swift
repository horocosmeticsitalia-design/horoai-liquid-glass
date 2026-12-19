import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// Esportazione dei dati di una cliente (diritto di accesso e portabilità, GDPR).
/// Il file si prepara sul telefono con quello che la scheda già mostra e si condivide
/// solo dove sceglie chi lo esporta. L'app non lo salva da nessuna parte.
nonisolated struct ClientExport: Transferable, Sendable {
    let data: Data
    let fileName: String

    @MainActor
    init(client: Client, services: [ServiceRecord], exportedAt: Date = .now) {
        let file = ExportFile(
            exportedAt: exportedAt,
            client: ExportClient(
                firstName: client.firstName,
                lastName: client.lastName,
                phone: client.phone,
                tone: client.tone,
                hairHealth: client.health.map { ExportHealth(roots: $0.roots, lengths: $0.lengths, ends: $0.ends) },
                notes: client.notes,
                consentToDataProcessing: client.consents.data,
                consentToPhotos: client.consents.photos,
                toCallBack: client.recall,
                createdAt: client.createdAt,
                lastServiceAt: client.lastServiceAt
            ),
            services: services.map {
                ExportService(
                    type: $0.type.rawValue,
                    date: $0.date,
                    colors: $0.colors,
                    oxidantVolumes: $0.oxidantVol,
                    minutes: $0.minutes,
                    outcome: $0.outcome,
                    notes: $0.notes,
                    application: $0.application.map(ExportApplication.init)
                )
            }
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        self.data = (try? encoder.encode(file)) ?? Data()
        self.fileName = Self.safeFileName("Horo AI - \(client.fullName).json")
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { export in export.data }
            .suggestedFileName { $0.fileName }
    }

    /// Niente barre o caratteri strani nel nome del file.
    static func safeFileName(_ name: String) -> String {
        let forbidden = CharacterSet(charactersIn: "/\\:?%*|\"<>").union(.controlCharacters)
        return String(name.unicodeScalars.filter { !forbidden.contains($0) })
    }
}

private nonisolated struct ExportFile: Encodable {
    let format = "horo-ai-cliente-v1"
    let exportedAt: Date
    let client: ExportClient
    let services: [ExportService]
}

private nonisolated struct ExportClient: Encodable {
    let firstName: String
    let lastName: String
    let phone: String?
    let tone: String
    let hairHealth: ExportHealth?
    let notes: String?
    let consentToDataProcessing: Bool
    let consentToPhotos: Bool
    let toCallBack: Bool
    let createdAt: Date?
    let lastServiceAt: Date?
}

private nonisolated struct ExportHealth: Encodable {
    let roots: Int
    let lengths: Int
    let ends: Int
}

private nonisolated struct ExportService: Encodable {
    let type: String
    let date: Date
    let colors: [String]
    let oxidantVolumes: Int
    let minutes: Int
    let outcome: String?
    let notes: String?
    let application: ExportApplication?
}

/// Com'è stata applicata la formula: stato, motivo e date. Senza i codici di chi ha lavorato,
/// che sono dati della squadra e non della cliente. I grammi seguiranno la decisione
/// sull'esportazione per ruolo, come quelli della formula prevista.
private nonisolated struct ExportApplication: Encodable {
    let status: String
    let reason: String?
    let confirmedAt: Date?
    /// Ultimo salvataggio della variazione da completare.
    let variationSavedAt: Date?

    @MainActor
    init(_ application: FormulaApplication) {
        status = application.kind.rawValue
        reason = application.reason
        confirmedAt = application.appliedAt
        variationSavedAt = application.draftAt
    }
}
