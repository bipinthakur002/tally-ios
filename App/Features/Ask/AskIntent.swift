import AppIntents
import SwiftData
import TallyCore

/// "Hey Siri, ask Tally about my spending". Also appears in Shortcuts and Spotlight.
struct AskSpendingIntent: AppIntent {
    static let title: LocalizedStringResource = "Ask Tally"
    static let description = IntentDescription(
        "Ask a question about your spending, for example how much you spent on coffee last month."
    )

    @Parameter(title: "Question", requestValueDialog: "What would you like to know about your spending?")
    var question: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let container = try ModelContainer(for: StoredReceipt.self)
        let receipts = try SwiftDataReceiptRepository(context: container.mainContext).all()
        let result = AskSpending()(question, over: receipts)
        return .result(dialog: IntentDialog(stringLiteral: AnswerText.sentence(result.query, result.answer)))
    }
}

struct TallyShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AskSpendingIntent(),
            phrases: [
                "Ask \(.applicationName) about my spending",
                "Ask \(.applicationName) a question",
            ],
            shortTitle: "Ask Tally",
            systemImageName: "sparkles"
        )
    }
}
