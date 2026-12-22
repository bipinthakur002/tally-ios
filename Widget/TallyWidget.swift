import SwiftUI
import TallyCore
import WidgetKit

struct SpendEntry: TimelineEntry {
    let date: Date
    let snapshot: SpendingSnapshot?
}

struct SpendProvider: TimelineProvider {
    func placeholder(in context: Context) -> SpendEntry {
        SpendEntry(date: .now, snapshot: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (SpendEntry) -> Void) {
        completion(SpendEntry(date: .now, snapshot: context.isPreview ? .preview : SpendingSnapshot.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SpendEntry>) -> Void) {
        // The app reloads this whenever receipts change; refresh hourly as a safety net.
        let entry = SpendEntry(date: .now, snapshot: SpendingSnapshot.load())
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(3600))))
    }
}

struct SpendWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SpendEntry

    var body: some View {
        if let s = entry.snapshot {
            content(s)
        } else {
            VStack(spacing: 6) {
                Image(systemName: "doc.text.viewfinder").font(.title2)
                Text("Scan a receipt to start").font(.footnote).multilineTextAlignment(.center)
            }
            .foregroundStyle(.secondary)
        }
    }

    private func money(_ value: Decimal, _ code: String) -> String {
        value.formatted(.currency(code: code))
    }

    @ViewBuilder
    private func content(_ s: SpendingSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("This month").font(.caption).foregroundStyle(.secondary)
            Text(money(s.monthTotal, s.currencyCode))
                .font(.system(family == .systemSmall ? .title2 : .largeTitle, design: .rounded, weight: .bold))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            if s.lastMonthTotal > 0 {
                let change = NSDecimalNumber(decimal: (s.monthTotal - s.lastMonthTotal) / s.lastMonthTotal).doubleValue
                Label("\(abs(change).formatted(.percent.precision(.fractionLength(0)))) \(change >= 0 ? "up" : "down")",
                      systemImage: change >= 0 ? "arrow.up.right" : "arrow.down.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(change >= 0 ? .orange : .green)
            }
            Spacer(minLength: 0)
            if let top = s.topCategory {
                if family == .systemSmall {
                    Text("Top: \(top.title)").font(.caption2).foregroundStyle(.secondary)
                } else {
                    HStack {
                        Label("Top: \(top.title)", systemImage: "chart.pie.fill")
                        Spacer()
                        Text(money(s.topCategoryTotal, s.currencyCode)).monospacedDigit()
                    }
                    .font(.footnote)
                    Text("\(s.receiptCount) receipts this month").font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SpendWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TallySpendWidget", provider: SpendProvider()) { entry in
            SpendWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Monthly spending")
        .description("This month's total, how it compares to last month, and your top category.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct TallyWidgetBundle: WidgetBundle {
    var body: some Widget { SpendWidget() }
}

extension SpendingSnapshot {
    static let preview = SpendingSnapshot(
        monthTotal: 671.5, lastMonthTotal: 810, topCategory: .groceries,
        topCategoryTotal: 280, receiptCount: 14, updated: .now, currencyCode: "USD"
    )
}
