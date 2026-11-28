import AppIntents
import SwiftUI
import WidgetKit

struct MatchControlValue: Sendable {
    let matchID: UUID?
    let title: String
    let roundLabel: String
    let canAdvance: Bool
}

struct MatchControlValueProvider: AppIntentControlValueProvider {
    func previewValue(configuration: SelectMatchControlIntent) -> MatchControlValue {
        MatchControlValue(
            matchID: nil,
            title: configuration.match?.gameTypeName ?? "Cornhole",
            roundLabel: "R3 • Next Round",
            canAdvance: true
        )
    }

    func currentValue(configuration: SelectMatchControlIntent) async throws -> MatchControlValue {
        let chosenID = configuration.match?.id
        return await MainActor.run {
            guard let match = TallyItWidgetStore.resolveMatch(id: chosenID) else {
                return MatchControlValue(
                    matchID: nil,
                    title: "Tally: It",
                    roundLabel: "No Active Match",
                    canAdvance: false
                )
            }
            let badge: String
            if match.isCompleted {
                badge = "Completed"
            } else if match.trackRounds {
                badge = "R\(match.currentRound) → Next"
            } else {
                badge = "Live Match"
            }
            return MatchControlValue(
                matchID: match.id,
                title: match.gameTypeName,
                roundLabel: badge,
                canAdvance: !match.isCompleted && match.trackRounds
            )
        }
    }
}

struct QuickAdvanceRoundControl: ControlWidget {
    static let kind = "TallyItQuickAdvanceRoundControl"

    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(
            kind: Self.kind,
            provider: MatchControlValueProvider()
        ) { value in
            ControlWidgetButton(action: AdvanceRoundIntent(matchID: value.matchID ?? UUID())) {
                Label(value.roundLabel, systemImage: "arrow.right.circle.fill")
                Text(value.title)
            }
            .tint(.blue)
        }
        .displayName("Next Round")
        .description("Advance your active Tally: It match to the next round right from Control Center.")
    }
}
