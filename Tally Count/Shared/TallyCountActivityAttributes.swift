#if canImport(ActivityKit)
import ActivityKit
import Foundation

nonisolated struct TallyCountActivityAttributes: ActivityAttributes, Sendable {
    nonisolated struct ContentState: Codable, Hashable, Sendable {
        let startDate: Date
        let targetDate: Date
        let hasTargetDate: Bool
        let isComplete: Bool
        let displayUnitRaw: String

        nonisolated init(
            startDate: Date,
            targetDate: Date,
            hasTargetDate: Bool,
            isComplete: Bool,
            displayUnitRaw: String
        ) {
            self.startDate = startDate
            self.targetDate = targetDate
            self.hasTargetDate = hasTargetDate
            self.isComplete = isComplete
            self.displayUnitRaw = displayUnitRaw
        }

        nonisolated var displayUnitStyle: DisplayUnitStyle {
            DisplayUnitStyle(rawValue: displayUnitRaw) ?? .auto
        }
    }

    let timerID: UUID
    let title: String
    let symbolName: String
    let colorToken: String
    let modeRaw: String
    let isAllDay: Bool

    nonisolated init(
        timerID: UUID,
        title: String,
        symbolName: String,
        colorToken: String,
        modeRaw: String,
        isAllDay: Bool
    ) {
        self.timerID = timerID
        self.title = title
        self.symbolName = symbolName
        self.colorToken = colorToken
        self.modeRaw = modeRaw
        self.isAllDay = isAllDay
    }

    nonisolated var mode: CountdownMode {
        CountdownMode(rawValue: modeRaw) ?? .countdown
    }

    nonisolated var colorTheme: CountdownThemeColor {
        CountdownThemeColor(rawValue: colorToken) ?? .blue
    }
}
#endif
