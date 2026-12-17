#if DEBUG
import Foundation

/// Horo AI finto per anteprime e test: risponde da solo, senza rete.
final class FakeAssistantService: AssistantService {
    private(set) var requests: [AssistantRequest] = []
    private var remaining = 30
    var delay: Duration = .milliseconds(400)

    func ask(_ request: AssistantRequest) async throws(AssistantError) -> AssistantReply {
        requests.append(request)
        try? await Task.sleep(for: delay)
        guard remaining > 0 else { throw .dailyLimit }
        remaining -= 1
        return AssistantReply(reply: Self.reply(for: request), remainingToday: remaining)
    }

    private static func reply(for request: AssistantRequest) -> String {
        if let tone = request.context?.tone {
            return "Bozza per base \(tone): 7.3 + 7.0 in parti uguali, 60 g con 20 vol, miscela 1 : 1,5, posa 35 minuti. Verifica con la scheda tecnica e il test di sensibilità 48 ore prima."
        }
        return "Su base 9 usa un tonalizzante viola: 9.2 con 10 vol, miscela 1 : 2, posa 10 minuti, controllando a vista. Verifica con la scheda tecnica e il test di sensibilità 48 ore prima."
    }
}
#endif
