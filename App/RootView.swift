import SwiftData
import SwiftUI
import TallyCore
import WidgetKit

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Query private var stored: [StoredReceipt]
    @State private var tab = Launch.initialTab

    var body: some View {
        TabView(selection: $tab) {
            ReceiptsView()
                .tabItem { Label("Receipts", systemImage: "doc.text.viewfinder") }
                .tag(0)
            InsightsView()
                .tabItem { Label("Insights", systemImage: "chart.pie") }
                .tag(1)
            AskView()
                .tabItem { Label("Ask", systemImage: "sparkles") }
                .tag(2)
        }
        .task {
            // Launch options used for README screenshots: -seedSamples -tab 1
            if Launch.seedSamples, stored.isEmpty {
                SampleData.receipts().forEach { context.insert(StoredReceipt($0)) }
            }
        }
        .onChange(of: stored.map(\.total)) { publishSnapshot() }
        .onAppear(perform: publishSnapshot)
    }

    /// Give the widget a fresh summary whenever the data changes.
    private func publishSnapshot() {
        SpendingSnapshot.make(
            from: stored.map(\.receipt),
            currencyCode: Locale.current.currency?.identifier ?? "USD"
        ).save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

enum Launch {
    static let seedSamples = ProcessInfo.processInfo.arguments.contains("-seedSamples")
    static var initialTab: Int {
        UserDefaults.standard.integer(forKey: "tab")   // reads "-tab N" from launch arguments
    }
}
