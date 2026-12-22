import SwiftUI
import TallyCore

struct RootView: View {
    @Environment(ReceiptLibrary.self) private var library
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
            if Launch.seedSamples, library.receipts.isEmpty {
                library.add(SampleData.receipts())
            }
        }
        .alert("Something went wrong", isPresented: .constant(library.errorMessage != nil)) {
            Button("OK") {}
        } message: {
            Text(library.errorMessage ?? "")
        }
    }
}
