import AppIntents
import SwiftUI
import WidgetKit

struct QuickRecordRoundControl: ControlWidget {
    static let kind = "TallyCanastaQuickRecordRoundControl"

    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(
            kind: Self.kind,
            provider: Provider()
        ) { value in
            ControlWidgetButton(action: RecordCanastaRoundShortcutIntent(game: value.entity)) {
                Label(value.title, systemImage: "suit.club.fill")
                Text(value.subtitle)
            }
        }
        .displayName("Record Canasta Round")
        .description("Jump straight to recording the next round of your active Canasta game.")
    }

    struct Value: Sendable {
        let entity: CanastaGameWidgetEntity?
        let title: String
        let subtitle: String
    }

    struct Provider: AppIntentControlValueProvider {
        func previewValue(configuration: SelectCanastaControlIntent) -> Value {
            Value(
                entity: nil,
                title: "Canasta",
                subtitle: "2,450 – 1,800"
            )
        }

        func currentValue(configuration: SelectCanastaControlIntent) async throws -> Value {
            let chosenID = configuration.game?.id
            return await MainActor.run {
                guard let game = TallyCanastaWidgetStore.resolveGame(id: chosenID) else {
                    return Value(entity: nil, title: "Canasta", subtitle: "New Game")
                }
                let matchup = game.isThreeTeams
                    ? "\(game.team1Name) vs \(game.team2Name) vs \(game.team3Name)"
                    : "\(game.team1Name) vs \(game.team2Name)"
                let scores = game.isThreeTeams
                    ? "\(game.team1Total) / \(game.team2Total) / \(game.team3Total)"
                    : "\(game.team1Total) – \(game.team2Total)"
                let entity = CanastaGameWidgetEntity(
                    id: game.gameID,
                    matchupTitle: matchup,
                    scoreSummary: scores,
                    isComplete: game.winner != nil
                )
                return Value(
                    entity: entity,
                    title: game.winner == nil ? "Record Round" : "Canasta",
                    subtitle: scores
                )
            }
        }
    }
}
