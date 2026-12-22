import Charts
import SwiftUI
import TallyCore

struct InsightsView: View {
    @Environment(ReceiptLibrary.self) private var library

    var body: some View {
        let insights = SpendingInsights.make(from: library.receipts)
        NavigationStack {
            ScrollView {
                if insights.isEmpty {
                    ContentUnavailableView("No data yet", systemImage: "chart.pie",
                                           description: Text("Add receipts on the Receipts tab."))
                        .padding(.top, 80)
                } else {
                    VStack(alignment: .leading, spacing: 28) {
                        Summary(insights: insights)
                        CategoryChart(totals: insights.byCategory)
                        MonthlyChart(totals: insights.byMonth)
                    }
                    .padding()
                }
            }
            .navigationTitle("Insights")
        }
    }

    private struct Summary: View {
        let insights: SpendingInsights

        var body: some View {
            VStack(alignment: .leading, spacing: 4) {
                Text("This month").font(.subheadline).foregroundStyle(.secondary)
                Text(insights.thisMonth.money)
                    .font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
                if let change = insights.changeFromLastMonth {
                    Label("\(abs(change).formatted(.percent.precision(.fractionLength(0)))) \(change >= 0 ? "more" : "less") than last month",
                          systemImage: change >= 0 ? "arrow.up.right" : "arrow.down.right")
                        .font(.footnote).foregroundStyle(change >= 0 ? .orange : .green)
                }
            }
        }
    }

    private struct CategoryChart: View {
        let totals: [SpendingInsights.CategoryTotal]

        var body: some View {
            VStack(alignment: .leading) {
                Text("By category").font(.headline)
                Chart(totals) { item in
                    SectorMark(angle: .value("Spent", item.total.double), innerRadius: .ratio(0.62), angularInset: 1.5)
                        .cornerRadius(4)
                        .foregroundStyle(by: .value("Category", item.category.title))
                }
                .frame(height: 240)
            }
        }
    }

    private struct MonthlyChart: View {
        let totals: [SpendingInsights.MonthTotal]

        var body: some View {
            VStack(alignment: .leading) {
                Text("By month").font(.headline)
                Chart(totals) { item in
                    BarMark(x: .value("Month", item.month, unit: .month), y: .value("Spent", item.total.double))
                        .cornerRadius(4)
                }
                .frame(height: 200)
            }
        }
    }
}
