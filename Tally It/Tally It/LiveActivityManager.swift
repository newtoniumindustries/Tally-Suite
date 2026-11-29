#if canImport(ActivityKit)
import ActivityKit
import Foundation
import OSLog
import TallyCore

@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()

    private init() {}

    var areActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    func isActive(for matchID: UUID) -> Bool {
        Activity<TallyItActivityAttributes>.activities.contains {
            $0.attributes.matchID == matchID
        }
    }

    /// Starts (or replaces) an interactive Live Activity on the Lock Screen & Dynamic Island.
    @discardableResult
    func start(for match: Match) async -> String? {
        guard areActivitiesEnabled else {
            return "Live Activities are turned off for Tally: It in iOS Settings."
        }

        await end(for: match.id)

        let attributes = TallyItActivityAttributes(
            matchID: match.id,
            gameTypeName: match.gameTypeName
        )
        let state = TallyItLiveActivityUpdater.makeContentState(from: match)
        let content = ActivityContent(state: state, staleDate: nil)

        do {
            _ = try Activity.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            return nil
        } catch {
            TallyLogger.ui.error("Failed to start Tally It Live Activity: \(error.localizedDescription, privacy: .public)")
            return "Could not start Live Activity (\(error.localizedDescription))."
        }
    }

    func updateIfActive(for match: Match) async {
        guard isActive(for: match.id) else { return }
        let needsRestart = Activity<TallyItActivityAttributes>.activities.contains {
            $0.attributes.matchID == match.id && $0.attributes.gameTypeName != match.gameTypeName
        }
        if needsRestart {
            _ = await start(for: match)
            return
        }
        let state = TallyItLiveActivityUpdater.makeContentState(from: match)
        await TallyItLiveActivityUpdater.updateIfActive(for: match.id, state: state)
    }

    func end(for matchID: UUID) async {
        await TallyItLiveActivityUpdater.end(for: matchID)
    }

    func reconcile(with matches: [Match]) async {
        let byID = Dictionary(matches.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let activeIDs = Set(Activity<TallyItActivityAttributes>.activities.map(\.attributes.matchID))
        for matchID in activeIDs {
            if let match = byID[matchID] {
                await updateIfActive(for: match)
            } else {
                await end(for: matchID)
            }
        }
    }
}
#endif
