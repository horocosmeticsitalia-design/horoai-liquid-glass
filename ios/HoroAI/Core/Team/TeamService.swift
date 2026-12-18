import FirebaseFirestore
import FirebaseFunctions
import Foundation

/// Una persona della squadra, come la vede l'app.
struct TeamMember: Identifiable, Equatable, Sendable {
    let id: String
    let displayName: String
    let jobRole: JobRole
    /// Titolare per il server.
    let isOwner: Bool
}

/// Un codice appena creato dal titolare. Il server ne conserva solo l'impronta.
struct TeamInvite: Equatable, Sendable {
    let code: String
    let expiresAt: Date

    /// "K7MPQ-R2XWZ": due gruppi da cinque, più facili da dettare.
    var formattedCode: String {
        guard code.count == 10 else { return code }
        return "\(code.prefix(5))-\(code.suffix(5))"
    }
}

/// Errori della squadra, con il testo da mostrare.
enum TeamError: Error, Equatable {
    case invalidCode
    case tooManyAttempts
    case alreadyMember
    case teamFull
    case tooManyInvites
    case notAllowed
    case network
    case unknown

    var message: String {
        switch self {
        case .invalidCode:
            String(localized: "Codice non valido o scaduto. Chiedi al titolare un codice nuovo.")
        case .tooManyAttempts:
            String(localized: "Troppi tentativi per oggi. Riprova domani.")
        case .alreadyMember:
            String(localized: "Fai già parte di un salone.")
        case .teamFull:
            String(localized: "Il salone ha già 20 persone.")
        case .tooManyInvites:
            String(localized: "Hai già 5 inviti in attesa. Aspetta che vengano usati o che scadano.")
        case .notAllowed:
            String(localized: "Solo il titolare del salone gestisce la squadra.")
        case .network:
            String(localized: "Nessuna connessione. Riprova quando sei online.")
        case .unknown:
            String(localized: "Qualcosa non ha funzionato. Riprova.")
        }
    }
}

/// Squadra del salone: le appartenenze le scrive solo il server, l'app le legge.
protocol TeamService: AnyObject {
    func members(salonID: String) async throws(TeamError) -> [TeamMember]
    func createInvite(salonID: String, jobRole: JobRole) async throws(TeamError) -> TeamInvite
    /// Entra nel salone del codice. Restituisce il salone.
    func acceptInvite(code: String) async throws(TeamError) -> String
    func removeMember(salonID: String, memberUID: String) async throws(TeamError)
}

/// Il codice di invito: 10 caratteri, scritti come preferisci.
enum TeamCode {
    static let length = 10

    static func normalized(_ value: String) -> String {
        value.uppercased().filter { !$0.isWhitespace && $0 != "-" }
    }

    /// Basta la lunghezza giusta per provare: il resto lo decide il server.
    static func isComplete(_ value: String) -> Bool {
        normalized(value).count == length
    }
}

final class FirebaseTeamService: TeamService {
    private nonisolated struct InviteRequest: Encodable, Sendable {
        let salonId: String
        let jobRole: String
    }

    private nonisolated struct InviteResult: Decodable, Sendable {
        let code: String
        let expiresAt: String
    }

    private nonisolated struct AcceptRequest: Encodable, Sendable {
        let code: String
    }

    private nonisolated struct AcceptResult: Decodable, Sendable {
        let salonId: String
    }

    private nonisolated struct RemoveRequest: Encodable, Sendable {
        let salonId: String
        let memberUid: String
    }

    private nonisolated struct RemoveResult: Decodable, Sendable {
        let removed: Bool
    }

    private let db: Firestore
    private let createCall: Callable<InviteRequest, InviteResult>
    private let acceptCall: Callable<AcceptRequest, AcceptResult>
    private let removeCall: Callable<RemoveRequest, RemoveResult>

    init(db: Firestore = .firestore()) {
        self.db = db
        let functions = Functions.functions(region: "europe-west1")
        var createCall = functions.httpsCallable("createInvite", requestAs: InviteRequest.self, responseAs: InviteResult.self)
        createCall.timeoutInterval = 30
        var acceptCall = functions.httpsCallable("acceptInvite", requestAs: AcceptRequest.self, responseAs: AcceptResult.self)
        acceptCall.timeoutInterval = 30
        var removeCall = functions.httpsCallable("removeMember", requestAs: RemoveRequest.self, responseAs: RemoveResult.self)
        removeCall.timeoutInterval = 30
        self.createCall = createCall
        self.acceptCall = acceptCall
        self.removeCall = removeCall
    }

    func members(salonID: String) async throws(TeamError) -> [TeamMember] {
        let snapshot: QuerySnapshot
        do {
            snapshot = try await db.collection("salons").document(salonID).collection("members").getDocuments()
        } catch {
            let nsError = error as NSError
            Log.account.error("Squadra non letta \(nsError.code, privacy: .public)")
            if nsError.domain == FirestoreErrorDomain, nsError.code == FirestoreErrorCode.unavailable.rawValue {
                throw .network
            }
            throw .unknown
        }
        let members = snapshot.documents.compactMap { document -> TeamMember? in
            guard let jobRole = (document.get("jobRole") as? String).flatMap(JobRole.init(rawValue:)) else { return nil }
            let name = (document.get("displayName") as? String) ?? ""
            return TeamMember(
                id: document.documentID,
                displayName: name,
                jobRole: jobRole,
                isOwner: document.get("role") as? String == "owner"
            )
        }
        // Prima il titolare, poi in ordine di nome.
        return members.sorted { lhs, rhs in
            if lhs.isOwner != rhs.isOwner { return lhs.isOwner }
            return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
        }
    }

    func createInvite(salonID: String, jobRole: JobRole) async throws(TeamError) -> TeamInvite {
        let result: InviteResult
        do {
            result = try await createCall.call(InviteRequest(salonId: salonID, jobRole: jobRole.rawValue))
        } catch {
            throw Self.map(error)
        }
        let expiresAt = (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(result.expiresAt))
            ?? Date.now.addingTimeInterval(48 * 3600)
        return TeamInvite(code: result.code, expiresAt: expiresAt)
    }

    func acceptInvite(code: String) async throws(TeamError) -> String {
        do {
            return try await acceptCall.call(AcceptRequest(code: TeamCode.normalized(code))).salonId
        } catch {
            throw Self.map(error)
        }
    }

    func removeMember(salonID: String, memberUID: String) async throws(TeamError) {
        do {
            _ = try await removeCall.call(RemoveRequest(salonId: salonID, memberUid: memberUID))
        } catch {
            throw Self.map(error)
        }
    }

    /// Nei log solo dominio e codice: mai il codice di invito.
    nonisolated static func map(_ error: any Error) -> TeamError {
        let nsError = error as NSError
        Log.account.error("Errore squadra \(nsError.domain, privacy: .public) \(nsError.code, privacy: .public)")
        if nsError.domain == NSURLErrorDomain { return .network }
        guard nsError.domain == FunctionsErrorDomain, let code = FunctionsErrorCode(rawValue: nsError.code) else {
            return .unknown
        }
        let reason = (nsError.userInfo[FunctionsErrorDetailsKey] as? [String: Any])?["reason"] as? String
        switch reason {
        case "invalid-code": return .invalidCode
        case "too-many-attempts": return .tooManyAttempts
        case "already-member": return .alreadyMember
        case "team-full": return .teamFull
        case "too-many-invites": return .tooManyInvites
        default: break
        }
        switch code {
        case .notFound: return .invalidCode
        case .unauthenticated, .permissionDenied: return .notAllowed
        case .unavailable, .deadlineExceeded: return .network
        default: return .unknown
        }
    }
}

#if DEBUG
/// Squadra finta per anteprime e test.
final class FakeTeamService: TeamService {
    var team: [TeamMember]
    var validCode = "K7MPQR2XWZ"
    var joinSalonID = "salon-team"
    var failure: TeamError?
    private(set) var invites: [JobRole] = []
    /// Chiamata quando qualcuno entra con il codice giusto.
    var onJoin: ((String) -> Void)?

    init(team: [TeamMember] = FakeTeamService.sampleTeam) {
        self.team = team
    }

    static let sampleTeam = [
        TeamMember(id: "uid-demo", displayName: "Giulia", jobRole: .owner, isOwner: true),
        TeamMember(id: "uid-marta", displayName: "Marta", jobRole: .colorist, isOwner: false),
    ]

    func members(salonID: String) async throws(TeamError) -> [TeamMember] {
        if let failure { throw failure }
        return team
    }

    func createInvite(salonID: String, jobRole: JobRole) async throws(TeamError) -> TeamInvite {
        if let failure { throw failure }
        invites.append(jobRole)
        return TeamInvite(code: validCode, expiresAt: Date.now.addingTimeInterval(48 * 3600))
    }

    func acceptInvite(code: String) async throws(TeamError) -> String {
        if let failure { throw failure }
        guard TeamCode.normalized(code) == validCode else { throw .invalidCode }
        onJoin?(joinSalonID)
        return joinSalonID
    }

    func removeMember(salonID: String, memberUID: String) async throws(TeamError) {
        if let failure { throw failure }
        team.removeAll { $0.id == memberUID }
    }
}
#endif
