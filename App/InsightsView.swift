import Charts
import SwiftData
import SwiftUI
import TallyCore

struct InsightsView: View {
    @Query private var stored: [StoredReceipt]
    private var receipts: [Receipt] { stored.map(\.receipt) }

    var body: some View {
        NavigationStack {
            ScrollView {
                if receipts.isEmpty {
                    ContentUnavailableView("No data yet", systemImage: "chart.pie",
                                           description: Text("Add receipts on the Receipts tab."))
                        .padding(.top, 80)
                } else {
                    VStack(alignment: .leading, spacing: 28) {
                        summary
                        categories
                        monthly
                    }
                    .padding()
                }
            }
            .navigationTitle("Insights")
        }
    }

    private func spent(monthsAgo: Int) -> Decimal {
        let calendar = Calendar.current
        guard let day = calendar.date(byAdding: .month, value: -monthsAgo, to: .now),
              let interval = calendar.dateInterval(of: .month, for: day) else { return 0 }
        return SpendingAnalytics.evaluate(SpendingQuery(interval: interval), over: receipts).amount
    }

    private var summary: some View {
        let now = spent(monthsAgo: 0), before = spent(monthsAgo: 1)
        return VStack(alignment: .leading, spacing: 4) {
            Text("This month").font(.subheadline).foregroundStyle(.secondary)
            Text(now.money).font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
            if before > 0 {
                let change = ((now - before) / before).double
                Label("\(abs(change).formatted(.percent.precision(.fractionLength(0)))) \(change >= 0 ? "more" : "less") than last month",
                      systemImage: change >= 0 ? "arrow.up.right" : "arrow.down.right")
                    .font(.footnote).foregroundStyle(change >= 0 ? .orange : .green)
            }
        }
    }

    private var categories: some View {
        VStack(alignment: .leading) {
            Text("By category").font(.headline)
            Chart(SpendingAnalytics.totalsByCategory(receipts), id: \.0) { item in
                SectorMark(angle: .value("Spent", item.1.double), innerRadius: .ratio(0.62), angularInset: 1.5)
                    .cornerRadius(4)
                    .foregroundStyle(by: .value("Category", item.0.title))
            }
            .frame(height: 240)
        }
    }

    private var monthly: some View {
        VStack(alignment: .leading) {
            Text("By month").font(.headline)
            Chart(SpendingAnalytics.monthlyTotals(receipts), id: \.0) { item in
                BarMark(x: .value("Month", item.0, unit: .month), y: .value("Spent", item.1.double))
                    .cornerRadius(4)
            }
            .frame(height: 200)
        }
    }
}
