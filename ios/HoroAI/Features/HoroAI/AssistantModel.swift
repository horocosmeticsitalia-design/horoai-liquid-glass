import Foundation
import Observation

/// La conversazione con Horo AI. Vive solo finché Horo AI è aperto: non si salva da nessuna parte.
@Observable
final class AssistantModel {
    struct Message: Identifiable, Equatable {
        let id = UUID()
        let role: AssistantTurn.Role
        /// Il testo nella bolla.
        let text: String
        /// Il testo inviato al server: per i suggerimenti con la cliente non contiene il nome.
        let prompt: String
    }

    /// Un suggerimento pronto: il titolo si vede, la domanda parte.
    struct Suggestion: Identifiable, Equatable {
        let title: String
        let prompt: String
        var id: String { title }
    }

    private(set) var messages: [Message] = []
    private(set) var isWaiting = false
    private(set) var error: AssistantError?
    private(set) var remainingToday: Int?
    var draft = ""

    /// Nome della cliente aperta, solo per i testi sullo schermo. Non parte mai.
    let clientFirstName: String?
    let context: AssistantContext?
    @ObservationIgnored private let service: (any AssistantService)?
    @ObservationIgnored private let salonID: String
    @ObservationIgnored private var task: Task<Void, Never>?

    init(service: (any AssistantService)?, salonID: String, client: Client?) {
        self.service = service
        self.salonID = salonID
        self.clientFirstName = client?.firstName
        self.context = client.map(AssistantContext.init(client:))
    }

    var trimmedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canSend: Bool {
        !trimmedDraft.isEmpty && !isWaiting && service != nil
    }

    var isEmpty: Bool {
        messages.isEmpty && !isWaiting
    }

    var suggestions: [Suggestion] {
        var list: [Suggestion] = []
        if let clientFirstName {
            list.append(Suggestion(
                title: String(localized: "Formula per \(clientFirstName)"),
                prompt: String(localized: "Proponi una formula per la cliente aperta, partendo dal suo tono di base.")
            ))
            if let ends = context?.healthEnds {
                let text = String(localized: "Come trattare le punte al \(ends)%")
                list.append(Suggestion(title: text, prompt: text))
            }
        } else {
            let text = String(localized: "Neutralizza i riflessi gialli su base 9")
            list.append(Suggestion(title: text, prompt: text))
        }
        let mix = String(localized: "Miscela 1 : 1,5 per 60 g")
        list.append(Suggestion(title: mix, prompt: mix))
        return list
    }

    func send() {
        let text = trimmedDraft
        guard canSend else { return }
        guard text.count <= AssistantLimits.messageMax else {
            error = .invalidQuestion
            return
        }
        draft = ""
        ask(text: text, prompt: text)
    }

    func ask(_ suggestion: Suggestion) {
        guard !isWaiting, service != nil else { return }
        ask(text: suggestion.title, prompt: suggestion.prompt)
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    /// Le ultime coppie domanda e risposta, come le vuole il server.
    func history() -> [AssistantTurn] {
        var turns: [AssistantTurn] = []
        var pendingQuestion: Message?
        for message in messages {
            switch message.role {
            case .user:
                pendingQuestion = message
            case .assistant:
                guard let question = pendingQuestion else { continue }
                turns.append(AssistantTurn(role: .user, text: question.prompt))
                turns.append(AssistantTurn(role: .assistant, text: String(message.text.prefix(AssistantLimits.historyTextMax))))
                pendingQuestion = nil
            }
        }
        return Array(turns.suffix(AssistantLimits.historyTurns))
    }

    private func ask(text: String, prompt: String) {
        guard let service else { return }
        let request = AssistantRequest(salonId: salonID, message: prompt, history: history(), context: context)
        let question = Message(role: .user, text: text, prompt: prompt)
        messages.append(question)
        isWaiting = true
        error = nil
        task = Task { [weak self] in
            do throws(AssistantError) {
                let reply = try await service.ask(request)
                guard let self, !Task.isCancelled else { return }
                messages.append(Message(role: .assistant, text: reply.reply, prompt: reply.reply))
                remainingToday = reply.remainingToday
                isWaiting = false
            } catch {
                guard let self, !Task.isCancelled else { return }
                // La domanda senza risposta torna nel campo, così si può correggere e rimandare.
                messages.removeAll { $0.id == question.id }
                if question.text == question.prompt, draft.isEmpty {
                    draft = question.text
                }
                self.error = error
                isWaiting = false
            }
        }
    }
}
