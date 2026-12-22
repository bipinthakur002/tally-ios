import SwiftData
import SwiftUI
import TallyCore

struct AskView: View {
    @Query private var stored: [StoredReceipt]
    @State private var question = ""
    @State private var result: Result?
    @State private var voice = VoiceInput()

    struct Result {
        var query: SpendingQuery
        var answer: SpendingAnswer
    }

    private let suggestions = [
        "How much did I spend on coffee last month?",
        "How many grocery receipts this month?",
        "Average dining spend this year",
    ]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        TextField("Ask about your spending", text: $question, axis: .vertical)
                            .submitLabel(.search)
                            .onSubmit { ask(question) }
                        Button {
                            Task { await voice.toggle() }
                        } label: {
                            Image(systemName: voice.isListening ? "mic.fill" : "mic")
                                .font(.title3)
                                .foregroundStyle(voice.isListening ? .red : .accentColor)
                                .symbolEffect(.pulse, isActive: voice.isListening)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(voice.isListening ? "Stop listening" : "Ask by voice")
                    }
                    if let error = voice.error {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }
                    ForEach(suggestions, id: \.self) { s in
                        Button(s) { question = s; ask(s) }.font(.footnote)
                    }
                }
                if let result {
                    Section("Answer") {
                        Text(AnswerText.headline(result.query, result.answer))
                            .font(.system(.title, design: .rounded, weight: .bold))
                        Text("\(result.answer.count) matching receipt\(result.answer.count == 1 ? "" : "s")")
                            .foregroundStyle(.secondary)
                    }
                    let matched = stored.filter { result.answer.matching.contains($0.id) }.sorted { $0.date > $1.date }
                    if !matched.isEmpty {
                        Section("Receipts") {
                            ForEach(matched.prefix(20)) { ReceiptsView.Row(receipt: $0.receipt) }
                        }
                    }
                }
            }
            .navigationTitle("Ask Tally")
            .onChange(of: voice.transcript) { _, text in
                if voice.isListening { question = text }
            }
            .onChange(of: voice.isListening) { wasListening, isListening in
                if wasListening, !isListening, !question.isEmpty { ask(question, speak: true) }
            }
            .task {
                // Launch option for README screenshots: -ask "how much on coffee last month"
                if let preset = UserDefaults.standard.string(forKey: "ask"), !preset.isEmpty {
                    question = preset
                    ask(preset)
                }
            }
        }
    }

    private func ask(_ text: String, speak: Bool = false) {
        let query = RuleBasedQueryParser().parse(text, now: .now)
        let answer = SpendingAnalytics.evaluate(query, over: stored.map(\.receipt))
        result = Result(query: query, answer: answer)
        if speak { voice.speak(AnswerText.sentence(query, answer)) }
    }
}
