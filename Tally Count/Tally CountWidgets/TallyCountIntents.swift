import AppIntents
import Foundation
import WidgetKit

// MARK: - Widget-Only Configuration Intents

struct SelectTimerWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Select Timer"
    static let description = IntentDescription("Choose a Countdown, Count Up, or Streak to display.")

    @Parameter(title: "Timer")
    var timer: TimerWidgetEntity?
}

enum TimersOverviewFilter: String, AppEnum, Sendable {
    case all
    case pinned
    case countdowns
    case countups
    case streaks

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Filter"
    static let caseDisplayRepresentations: [TimersOverviewFilter: DisplayRepresentation] = [
        .all: "All Active",
        .pinned: "Pinned Only",
        .countdowns: "Countdowns",
        .countups: "Count Ups",
        .streaks: "Streaks"
    ]
}

struct SelectOverviewFilterIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Filter Timers"
    static let description = IntentDescription("Choose which timers appear in your overview widget.")

    @Parameter(title: "Filter", default: .all)
    var filter: TimersOverviewFilter
}

struct SelectStreakControlIntent: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Select Daily Streak"
    static let description = IntentDescription("Choose which daily streak to check in from Control Center.")

    @Parameter(title: "Streak")
    var streak: StreakWidgetEntity?
}
