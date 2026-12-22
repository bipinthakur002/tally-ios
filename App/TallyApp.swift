import SwiftData
import SwiftUI
import TallyCore

/// Composition root: the only place that knows which concrete storage and publisher the app uses.
@main
struct TallyApp: App {
    private let container: ModelContainer
    @State private var library: ReceiptLibrary

    init() {
        let container: ModelContainer
        do {
            container = try ModelContainer(for: StoredReceipt.self)
        } catch {
            fatalError("Couldn't open the receipt store: \(error)")
        }
        self.container = container
        _library = State(initialValue: ReceiptLibrary(
            repository: SwiftDataReceiptRepository(context: container.mainContext),
            publisher: WidgetSnapshotPublisher(),
            currencyCode: Locale.current.currency?.identifier ?? "USD"
        ))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(library)
        }
        .modelContainer(container)
    }
}
