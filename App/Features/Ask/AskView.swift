import SwiftUI
import TallyCore

struct AskView: View {
    @Environment(ReceiptLibrary.self) private var library
    @State private var model = AskViewModel()
    @FocusState private var focused: Bool

    private let suggestions = [
        "How much did I spend on coffee last month?",
        "How many grocery receipts this month?",
        "Average dining spend this year",
    ]

    private var voice: VoiceInput { model.voice }

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        TextField("Ask about your spending", text: $model.question)
                            .focused($focused)
                            .submitLabel(.search)
                            .onSubmit { ask(model.question) }
                            .autocorrectionDisabled()
                        Button {
                            focused = false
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

                    if voice.isListening {
                        VStack(alignment: .leading, spacing: 4) {
                            Label("Listening…", systemImage: "waveform")
                                .foregroundStyle(.red)
                                .symbolEffect(.variableColor.iterative, isActive: true)
                            Text(voice.transcript.isEmpty ? "Say something like “coffee last month”" : voice.transcript)
                                .foregroundStyle(voice.transcript.isEmpty ? .secondary : .primary)
                        }
                    }
                    if let error = voice.error {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }

                    Button { ask(model.question) } label: {
                        Label("Ask", systemImage: "arrow.up.circle.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!model.canAsk)

                    ForEach(suggestions, id: \.self) { s in
                        Button(s) { model.question = s; ask(s) }.font(.footnote)
                    }
                }

                if library.receipts.isEmpty {
                    Section {
                        Text("No receipts yet. Add some on the Receipts tab, then ask about them here.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }

                if let result = model.result {
                    Section("Understood as") {
                        Label(result.query.summary, systemImage: "text.magnifyingglass")
                            .font(.footnote)
                    }
                    Section("Answer") {
                        Text(AnswerText.headline(result.query, result.answer))
                            .font(.system(.title, design: .rounded, weight: .bold))
                        Text(result.answer.count == 0
                             ? "No matching receipts"
                             : "\(result.answer.count) matching receipt\(result.answer.count == 1 ? "" : "s")")
                            .foregroundStyle(.secondary)
                    }
                    if !result.receipts.isEmpty {
                        Section("Receipts") {
                            ForEach(result.receipts.prefix(20)) { ReceiptRow(receipt: $0) }
                        }
                    }
                }
            }
            .navigationTitle("Ask Tally")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focused = false }
                }
            }
            .onChange(of: voice.transcript) { _, text in model.transcriptChanged(text) }
            .onChange(of: voice.isListening) { wasListening, isListening in
                if wasListening, !isListening, model.canAsk { ask(model.question, speak: true) }
            }
            .task {
                if let preset = Launch.question {
                    model.question = preset
                    ask(preset)
                }
            }
        }
    }

    private func ask(_ text: String, speak: Bool = false) {
        focused = false
        model.ask(text, over: library.receipts, speak: speak)
    }
}
