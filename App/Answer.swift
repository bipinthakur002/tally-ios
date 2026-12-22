import Foundation
import TallyCore

/// One place that turns a query result into words, shared by the Ask screen, voice and Siri.
enum AnswerText {
    static func headline(_ query: SpendingQuery, _ answer: SpendingAnswer) -> String {
        if query.metric == .count {
            let n = NSDecimalNumber(decimal: answer.amount).intValue
            return "\(n) receipt\(n == 1 ? "" : "s")"
        }
        return answer.amount.money
    }

    static func sentence(_ query: SpendingQuery, _ answer: SpendingAnswer) -> String {
        guard answer.count > 0 else { return "I couldn't find any matching receipts." }
        if query.metric == .count { return "You have \(headline(query, answer))." }
        let label = query.metric == .average ? "On average, " : "You spent "
        return "\(label)\(headline(query, answer)) across \(answer.count) receipt\(answer.count == 1 ? "" : "s")."
    }
}
