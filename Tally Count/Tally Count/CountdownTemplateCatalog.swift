import Foundation

struct CountdownTemplate: Identifiable, Sendable {
    let id: String
    let label: String
    let title: String
    let icon: String
    let color: CountdownThemeColor
    let mode: CountdownMode
    let isAllDay: Bool
    let hasGoalTarget: Bool
    let durationDays: Int
    let repeatRule: RepeatRule
    let activeWeekdaysMask: Int
    let displayUnitStyle: DisplayUnitStyle
    let alertsEnabled: Bool
    let alertAtCompletion: Bool
    let alertLeadMinutes: Int
    let dailyReminderHour: Int
    let dailyReminderMinute: Int
}

enum CountdownTemplateCatalog {
    static let all: [CountdownTemplate] = [
        CountdownTemplate(
            id: "vacation",
            label: "Vacation",
            title: "Vacation",
            icon: "✈️",
            color: .blue,
            mode: .countdown,
            isAllDay: true,
            hasGoalTarget: true,
            durationDays: 30,
            repeatRule: .none,
            activeWeekdaysMask: WeekdayMask.allDays,
            displayUnitStyle: .daysOnly,
            alertsEnabled: true,
            alertAtCompletion: true,
            alertLeadMinutes: 1440,
            dailyReminderHour: 20,
            dailyReminderMinute: 0
        ),
        CountdownTemplate(
            id: "birthday",
            label: "Birthday",
            title: "Birthday",
            icon: "🎂",
            color: .purple,
            mode: .countdown,
            isAllDay: true,
            hasGoalTarget: true,
            durationDays: 60,
            repeatRule: .yearly,
            activeWeekdaysMask: WeekdayMask.allDays,
            displayUnitStyle: .monthsAndDays,
            alertsEnabled: true,
            alertAtCompletion: true,
            alertLeadMinutes: 1440,
            dailyReminderHour: 20,
            dailyReminderMinute: 0
        ),
        CountdownTemplate(
            id: "workout",
            label: "Workout (M–F)",
            title: "Daily Workout",
            icon: "🔥",
            color: .orange,
            mode: .streak,
            isAllDay: true,
            hasGoalTarget: false,
            durationDays: 30,
            repeatRule: .none,
            activeWeekdaysMask: WeekdayMask.weekdays,
            displayUnitStyle: .auto,
            alertsEnabled: true,
            alertAtCompletion: false,
            alertLeadMinutes: 0,
            dailyReminderHour: 18,
            dailyReminderMinute: 0
        ),
        CountdownTemplate(
            id: "reading",
            label: "30-Day Read",
            title: "Read 20 Min",
            icon: "📚",
            color: .indigo,
            mode: .streak,
            isAllDay: true,
            hasGoalTarget: true,
            durationDays: 30,
            repeatRule: .none,
            activeWeekdaysMask: WeekdayMask.allDays,
            displayUnitStyle: .auto,
            alertsEnabled: true,
            alertAtCompletion: false,
            alertLeadMinutes: 0,
            dailyReminderHour: 21,
            dailyReminderMinute: 0
        ),
        CountdownTemplate(
            id: "push20",
            label: "20-Day Push",
            title: "20-Day Challenge",
            icon: "🎯",
            color: .green,
            mode: .countup,
            isAllDay: true,
            hasGoalTarget: true,
            durationDays: 20,
            repeatRule: .none,
            activeWeekdaysMask: WeekdayMask.allDays,
            displayUnitStyle: .auto,
            alertsEnabled: true,
            alertAtCompletion: true,
            alertLeadMinutes: 0,
            dailyReminderHour: 20,
            dailyReminderMinute: 0
        ),
        CountdownTemplate(
            id: "holiday",
            label: "Holiday",
            title: "Holiday",
            icon: "🎄",
            color: .red,
            mode: .countdown,
            isAllDay: true,
            hasGoalTarget: true,
            durationDays: 45,
            repeatRule: .yearly,
            activeWeekdaysMask: WeekdayMask.allDays,
            displayUnitStyle: .weeksAndDays,
            alertsEnabled: false,
            alertAtCompletion: true,
            alertLeadMinutes: 0,
            dailyReminderHour: 20,
            dailyReminderMinute: 0
        ),
        CountdownTemplate(
            id: "anniversary",
            label: "Anniversary",
            title: "Anniversary",
            icon: "❤️",
            color: .red,
            mode: .countup,
            isAllDay: true,
            hasGoalTarget: false,
            durationDays: 365,
            repeatRule: .none,
            activeWeekdaysMask: WeekdayMask.allDays,
            displayUnitStyle: .monthsAndDays,
            alertsEnabled: false,
            alertAtCompletion: false,
            alertLeadMinutes: 0,
            dailyReminderHour: 20,
            dailyReminderMinute: 0
        )
    ]
}
