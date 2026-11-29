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

    func isActive(for gameID: UUID) -> Bool {
        Activity<TallyCanastaActivityAttributes>.activities.contains {
            $0.attributes.gameID == gameID
        }
    }

    /// Starts (or replaces) a Canasta Live Activity on the Lock Screen & Dynamic Island.
    @discardableResult
    func start(for game: CanastaGame) async -> String? {
        guard areActivitiesEnabled else {
            return "Live Activities are turned off for Tally: Canasta in iOS Settings."
        }

        await end(for: game.gameID)

        let label = game.ruleSetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Canasta"
            : game.ruleSetName
        let attributes = TallyCanastaActivityAttributes(
            gameID: game.gameID,
            ruleLabel: label
        )
        let state = TallyCanastaLiveActivityUpdater.makeContentState(from: game)
        let content = ActivityContent(state: state, staleDate: nil)

        do {
            _ = try Activity.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            return nil
        } catch {
            TallyLogger.ui.error("Failed to start Tally Canasta Live Activity: \(error.localizedDescription, privacy: .public)")
            return "Could not start Live Activity (\(error.localizedDescription))."
        }
    }

    func updateIfActive(for game: CanastaGame) async {
        guard isActive(for: game.gameID) else { return }
        let state = TallyCanastaLiveActivityUpdater.makeContentState(from: game)
        await TallyCanastaLiveActivityUpdater.updateIfActive(for: game.gameID, state: state)
    }

    func end(for gameID: UUID) async {
        await TallyCanastaLiveActivityUpdater.end(for: gameID)
    }

    func reconcile(with games: [CanastaGame]) async {
        let byID = Dictionary(games.map { ($0.gameID, $0) }, uniquingKeysWith: { first, _ in first })
        let activeIDs = Set(Activity<TallyCanastaActivityAttributes>.activities.map(\.attributes.gameID))
        for gameID in activeIDs {
            if let game = byID[gameID] {
                await updateIfActive(for: game)
            } else {
                await end(for: gameID)
            }
        }
    }
}
#endif
