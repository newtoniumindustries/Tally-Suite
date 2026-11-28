import AppIntents
import Foundation
import WidgetKit

// MARK: - Widget & Control Configuration Intents

struct SelectMatchWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose Match"
    static let description = IntentDescription("Pick a match to score, or leave empty to automatically follow your latest active match.")

    @Parameter(title: "Match")
    var match: MatchWidgetEntity?

    init() {}

    init(match: MatchWidgetEntity? = nil) {
        self.match = match
    }
}

struct SelectStandingsFilterIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Standings Filter"
    static let description = IntentDescription("Pick a specific game type, or leave empty to view standings across All Games.")

    @Parameter(title: "Game Type")
    var gameType: GameTypeWidgetEntity?

    init() {}

    init(gameType: GameTypeWidgetEntity? = nil) {
        self.gameType = gameType
    }
}

struct SelectMatchControlIntent: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Choose Match"
    static let description = IntentDescription("Pick a match to advance rounds from Control Center, or leave empty for your latest active match.")

    @Parameter(title: "Match")
    var match: MatchWidgetEntity?
}
