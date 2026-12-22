import SwiftUI
import TallyCore

struct ReceiptRow: View {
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
                ForEach(receipt.items) { ItemRow(item: $0) }
                if receipt.tax != 0 { LabeledContent("Tax & fees", value: receipt.tax.money) }
                LabeledContent("Total", value: receipt.total.money).bold()
            }
        }
        .navigationTitle(receipt.merchant)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ItemRow: View {
    let item: LineItem

    var body: some View {
        LabeledContent(item.quantity > 1 ? "\(item.quantity) × \(item.name)" : item.name, value: item.price.money)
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
    private let source: ExtractedReceipt.Source
    let onSave: (Receipt) -> Void

    init(receipt r: ExtractedReceipt, onSave: @escaping (Receipt) -> Void) {
        _merchant = State(initialValue: r.merchant)
        _date = State(initialValue: r.date ?? .now)
        _total = State(initialValue: r.total ?? r.items.reduce(0) { $0 + $1.price })
        _category = State(initialValue: r.category)
        items = r.items
        tax = r.tax ?? 0
        confidence = r.confidence
        source = r.source
        self.onSave = onSave
    }

    /// The receipt as currently edited. Used for saving and for the "doesn't add up" check.
    private var current: Receipt {
        Receipt(merchant: merchant, date: date, items: items, tax: tax, total: total, category: category)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label("Detected: \(merchant) · \(category.title)", systemImage: "wand.and.stars")
                    HStack {
                        Label(source == .onDeviceAI ? "Read with on-device AI" : "Read with rules",
                              systemImage: source == .onDeviceAI ? "sparkles" : "text.magnifyingglass")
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
                        ForEach(items) { ItemRow(item: $0) }
                        if tax != 0 { LabeledContent("Tax & fees", value: tax.money) }
                        if abs(current.unexplainedAmount.double) > 0.011 {
                            Label("\(current.unexplainedAmount.money) of the total isn't explained by the items and fees. Check it against the receipt.",
                                  systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote)
                                .foregroundStyle(.orange)
                        }
                    }
                }
            }
            .navigationTitle("Review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(current) }
                        .disabled(merchant.isEmpty || total <= 0)
                }
            }
        }
    }
}
