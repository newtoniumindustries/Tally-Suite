#if canImport(ActivityKit)
import ActivityKit
import Foundation

nonisolated struct TallyCanastaActivityAttributes: ActivityAttributes, Sendable {
    nonisolated struct TeamState: Codable, Hashable, Identifiable, Sendable {
        let slotRaw: Int
        let name: String
        let total: Int
        let openingMeld: Int
        let colorToken: String
        let symbolName: String

        var id: Int { slotRaw }

        var resolvedColor: TallyCanastaTeamColor {
            TallyCanastaTeamColor.resolved(token: colorToken, fallbackIndex: slotRaw)
        }
    }

    nonisolated struct ContentState: Codable, Hashable, Sendable {
        let targetScore: Int
        let roundsPlayed: Int
        let winner: String?
        let isTiedAtOrAboveTarget: Bool
        let dealerSlotRaw: Int?
        let teams: [TeamState]

        var statusBadge: String {
            if let winner { return "\(winner) Wins!" }
            if isTiedAtOrAboveTarget { return "Tied!" }
            return roundsPlayed == 0 ? "Round 1" : "After R\(roundsPlayed)"
        }
    }

    let gameID: UUID
    let ruleLabel: String
}

/// Extension-safe helper so both the host app and AppIntents can update or end Canasta
/// Live Activities without Swift 6 region-isolation issues.
nonisolated enum TallyCanastaLiveActivityUpdater {
    @MainActor
    static func makeContentState(from game: CanastaGame) -> TallyCanastaActivityAttributes.ContentState {
        let teams = game.activeTeamSlots.map { slot -> TallyCanastaActivityAttributes.TeamState in
            let score = game.teamTotal(for: slot)
            return TallyCanastaActivityAttributes.TeamState(
                slotRaw: slot.rawValue,
                name: game.teamName(for: slot),
                total: score,
                openingMeld: game.openingMeld(for: score),
                colorToken: game.teamColorToken(for: slot),
                symbolName: game.teamSymbol(for: slot)
            )
        }
        return TallyCanastaActivityAttributes.ContentState(
            targetScore: game.targetScore,
            roundsPlayed: game.rounds.count,
            winner: game.winner,
            isTiedAtOrAboveTarget: game.isTiedAtOrAboveTarget,
            dealerSlotRaw: game.currentDealerSlot?.rawValue,
            teams: teams
        )
    }

    static func updateIfActive(for gameID: UUID, state: TallyCanastaActivityAttributes.ContentState) async {
        let matching = Activity<TallyCanastaActivityAttributes>.activities.filter {
            $0.attributes.gameID == gameID
        }
        guard !matching.isEmpty else { return }
        let content = ActivityContent(state: state, staleDate: nil)
        for activity in matching {
            await activity.update(content)
        }
    }

    static func end(for gameID: UUID) async {
        let matching = Activity<TallyCanastaActivityAttributes>.activities.filter {
            $0.attributes.gameID == gameID
        }
        for activity in matching {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
#endif
