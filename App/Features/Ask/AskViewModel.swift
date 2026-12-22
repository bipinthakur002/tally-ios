import Observation
import TallyCore

/// Question in, answer out. Voice input fills the question; speaking the answer is optional.
@MainActor
@Observable
final class AskViewModel {
    var question = ""
    private(set) var result: AskSpending.Result?
    let voice = VoiceInput()

    private let askSpending = AskSpending()

    var canAsk: Bool { !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func ask(_ text: String, over receipts: [Receipt], speak: Bool = false) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let outcome = askSpending(trimmed, over: receipts)
        result = outcome
        if speak { voice.speak(AnswerText.sentence(outcome.query, outcome.answer)) }
    }

    /// While listening, the live transcript replaces the question.
    func transcriptChanged(_ text: String) {
        if voice.isListening { question = text }
    }
}
