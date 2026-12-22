import TallyCore
import WidgetKit

/// Hands the latest totals to the home screen widget through the shared App Group.
@MainActor
struct WidgetSnapshotPublisher: SnapshotPublishing {
    func publish(_ snapshot: SpendingSnapshot) {
        snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
