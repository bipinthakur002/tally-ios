import PhotosUI
import SwiftData
import SwiftUI
import TallyCore

struct ReceiptsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \StoredReceipt.date, order: .reverse) private var stored: [StoredReceipt]

    @State private var picked: PhotosPickerItem?
    @State private var draft: Draft?
    @State private var busy = false
    @State private var showPaste = false

    struct Draft: Identifiable {
        let id = UUID()
        var receipt: ExtractedReceipt
        var usedAI: Bool
    }

    var body: some View {
        NavigationStack {
            Group {
                if stored.isEmpty { emptyState } else { list }
            }
            .navigationTitle("Receipts")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { menu }
                ToolbarItem(placement: .topBarTrailing) {
                    PhotosPicker(selection: $picked, matching: .images) {
                        Label("Scan", systemImage: "camera.viewfinder")
                    }
                }
            }
            .overlay { if busy { ProgressView("Reading receipt…").padding().background(.regularMaterial, in: .rect(cornerRadius: 12)) } }
            .onChange(of: picked) { _, item in Task { await read(item) } }
            .sheet(item: $draft) { draft in
                ReviewView(draft: draft) { saved in
                    context.insert(StoredReceipt(saved))
                    self.draft = nil
                }
            }
            .sheet(isPresented: $showPaste) { PasteView { text in Task { await extract(text) } } }
        }
    }

    private var list: some View {
        List {
            ForEach(stored) { item in
                NavigationLink { ReceiptDetail(receipt: item.receipt) } label: { Row(receipt: item.receipt) }
            }
            .onDelete { offsets in offsets.map { stored[$0] }.forEach(context.delete) }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No receipts yet", systemImage: "doc.text.viewfinder")
        } description: {
            Text("Scan a receipt photo, paste receipt text, or load sample data to explore.")
        } actions: {
            Button("Load sample data", action: loadSamples).buttonStyle(.borderedProminent)
        }
    }

    private var menu: some View {
        Menu {
            Button("Paste receipt text", systemImage: "doc.on.clipboard") { showPaste = true }
            Button("Load sample data", systemImage: "square.and.arrow.down", action: loadSamples)
            Button("Delete all", systemImage: "trash", role: .destructive) {
                stored.forEach(context.delete)
            }
        } label: { Label("More", systemImage: "ellipsis.circle") }
    }

    private func loadSamples() {
        SampleData.receipts().forEach { context.insert(StoredReceipt($0)) }
    }

    private func read(_ item: PhotosPickerItem?) async {
        guard let item, let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else { return }
        busy = true
        defer { busy = false; picked = nil }
        let text = (try? await TextRecognizer.text(in: image)) ?? ""
        await extract(text)
    }

    private func extract(_ text: String) async {
        busy = true
        defer { busy = false }
        if let outcome = try? await HybridExtractor().run(text) {
            draft = Draft(receipt: outcome.receipt, usedAI: outcome.usedAI)
        }
    }

    struct Row: View {
        let receipt: Receipt
        var body: some View {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(receipt.merchant).font(.headline)
                    Text("\(receipt.category.title) · \(receipt.date.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(receipt.total.money).monospacedDigit()
            }
        }
    }
}

struct ReceiptDetail: View {
    let receipt: Receipt
    var body: some View {
        List {
            Section {
                LabeledContent("Merchant", value: receipt.merchant)
                LabeledContent("Date", value: receipt.date.formatted(date: .long, time: .omitted))
                LabeledContent("Category", value: receipt.category.title)
            }
            Section("Items") {
                ForEach(receipt.items) { item in
                    LabeledContent(item.quantity > 1 ? "\(item.quantity) × \(item.name)" : item.name,
                                   value: item.price.money)
                }
                if receipt.tax > 0 { LabeledContent("Tax", value: receipt.tax.money) }
                LabeledContent("Total", value: receipt.total.money).bold()
            }
        }
        .navigationTitle(receipt.merchant)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PasteView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text = SampleData.sampleReceiptText
    let onRead: (String) -> Void

    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .font(.system(.body, design: .monospaced))
                .padding(8)
                .navigationTitle("Receipt text")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Read") { dismiss(); onRead(text) }
                    }
                }
        }
    }
}

/// Always show what was extracted before saving. AI can be wrong, so the person has the last word.
struct ReviewView: View {
    @State private var merchant: String
    @State private var date: Date
    @State private var total: Decimal
    @State private var category: SpendingCategory
    private let items: [LineItem]
    private let tax: Decimal
    private let confidence: Double
    private let usedAI: Bool
    let onSave: (Receipt) -> Void

    init(draft: ReceiptsView.Draft, onSave: @escaping (Receipt) -> Void) {
        let r = draft.receipt
        _merchant = State(initialValue: r.merchant)
        _date = State(initialValue: r.date ?? .now)
        _total = State(initialValue: r.total ?? r.items.reduce(0) { $0 + $1.price })
        _category = State(initialValue: r.category)
        items = r.items
        tax = r.tax ?? 0
        confidence = r.confidence
        usedAI = draft.usedAI
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Label(usedAI ? "Read with on-device AI" : "Read with rules",
                              systemImage: usedAI ? "sparkles" : "text.magnifyingglass")
                        Spacer()
                        Text("\(Int(confidence * 100))% sure").foregroundStyle(confidence >= 1 ? .green : .orange)
                    }
                    .font(.footnote)
                }
                Section("Details") {
                    TextField("Merchant", text: $merchant)
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Total", value: $total, format: .number).keyboardType(.decimalPad)
                    Picker("Category", selection: $category) {
                        ForEach(SpendingCategory.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                }
                if !items.isEmpty {
                    Section("Items") {
                        ForEach(items) { LabeledContent($0.quantity > 1 ? "\($0.quantity) × \($0.name)" : $0.name, value: $0.price.money) }
                    }
                }
            }
            .navigationTitle("Review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(Receipt(merchant: merchant, date: date, items: items, tax: tax,
                                       total: total, category: category))
                    }
                    .disabled(merchant.isEmpty || total <= 0)
                }
            }
        }
    }
}
