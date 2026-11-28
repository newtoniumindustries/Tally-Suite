#if canImport(ActivityKit)
import ActivityKit
import Foundation

nonisolated struct TallyItActivityAttributes: ActivityAttributes, Sendable {
    nonisolated struct TeamState: Codable, Hashable, Identifiable, Sendable {
        let entryID: UUID
        let name: String
        let score: Int
        let roundDelta: Int
        let colorToken: String
        let symbolName: String
        let sortOrder: Int
        let isWinner: Bool

        var id: UUID { entryID }

        var resolvedColor: TallyItTeamColor {
            TallyItTeamColor.resolved(token: colorToken, fallbackIndex: sortOrder)
        }
    }

    nonisolated struct ContentState: Codable, Hashable, Sendable {
        let currentRound: Int
        let maxRounds: Int?
        let targetScore: Int?
        let trackRounds: Bool
        let isCompleted: Bool
        let trackDealer: Bool
        let dealerEntryID: UUID?
        let primaryIncrement: Int
        let winnerBannerText: String?
        let teams: [TeamState]

        var roundBadge: String {
            if isCompleted { return "Final" }
            if !trackRounds { return "Live" }
            if let maxRounds, maxRounds > 0 {
                return "R\(min(currentRound, maxRounds))/\(maxRounds)"
            }
            return "R\(currentRound)"
        }
    }

    let matchID: UUID
    let gameTypeName: String
}

/// Extension-safe helper so both the host app and interactive Widget/Control/Siri AppIntents
/// can keep active Match Live Activities synchronized without Swift 6 region-isolation issues.
nonisolated enum TallyItLiveActivityUpdater {
    @MainActor
    static func makeContentState(from match: Match) -> TallyItActivityAttributes.ContentState {
        let sorted = match.sortedEntries
        let positiveInc = match.increments.filter { $0 > 0 }.sorted().first ?? 1
        let dealerID = match.currentDealerEntry?.id
        return TallyItActivityAttributes.ContentState(
            currentRound: match.currentRound,
            maxRounds: match.activeMaxRounds,
            targetScore: match.targetScore,
            trackRounds: match.trackRounds,
            isCompleted: match.isCompleted,
            trackDealer: match.trackDealer,
            dealerEntryID: dealerID,
            primaryIncrement: positiveInc,
            winnerBannerText: match.winnerBannerText,
            teams: sorted.prefix(4).map { entry in
                TallyItActivityAttributes.TeamState(
                    entryID: entry.id,
                    name: entry.teamName,
                    score: entry.score,
                    roundDelta: entry.currentRoundDelta,
                    colorToken: entry.colorToken,
                    symbolName: entry.symbolName,
                    sortOrder: entry.sortOrder,
                    isWinner: match.isHighlightedWinner(entry)
                )
            }
        )
    }

    static func updateIfActive(
        for matchID: UUID,
        state: TallyItActivityAttributes.ContentState
    ) async {
        let content = ActivityContent(state: state, staleDate: nil)
        for activity in Activity<TallyItActivityAttributes>.activities where activity.attributes.matchID == matchID {
            await activity.update(content)
        }
    }

    static func end(for matchID: UUID) async {
        for activity in Activity<TallyItActivityAttributes>.activities where activity.attributes.matchID == matchID {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
#endif
