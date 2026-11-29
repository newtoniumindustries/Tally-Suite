import AppIntents
import Foundation

// MARK: - Widget & Control Configuration Intents (Extension Only)

struct SelectCanastaGameIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose Canasta Game"
    static let description = IntentDescription("Pick a Canasta game to display, or leave empty to automatically follow your latest active game.")

    @Parameter(title: "Game")
    var game: CanastaGameWidgetEntity?

    init() {}

    init(game: CanastaGameWidgetEntity? = nil) {
        self.game = game
    }
}

struct SelectCanastaControlIntent: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Choose Canasta Game"
    static let description = IntentDescription("Pick a Canasta game for this Control Center button, or leave empty for your active game.")

    @Parameter(title: "Game")
    var game: CanastaGameWidgetEntity?

    init() {}

    init(game: CanastaGameWidgetEntity? = nil) {
        self.game = game
    }
}
