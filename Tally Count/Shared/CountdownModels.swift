import Foundation
import SwiftData
import SwiftUI
import TallyCore

// MARK: - Domain Enums

nonisolated enum CountdownMode: String, CaseIterable, Identifiable, Sendable {
    case countdown
    case countup
    case streak

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .countdown: return "Countdown"
        case .countup: return "Count Up"
        case .streak: return "Streak"
        }
    }

    var systemImage: String {
        switch self {
        case .countdown: return "hourglass"
        case .countup: return "arrow.up.forward.circle"
        case .streak: return "flame.fill"
        }
    }
}

nonisolated enum RepeatRule: String, CaseIterable, Identifiable, Sendable {
    case none
    case daily
    case weekly
    case biweekly
    case monthly
    case yearly
    case customDays

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .none: return "Never"
        case .daily: return "Daily"
        case .weekly: return "Weekly"
        case .biweekly: return "Every 2 Weeks"
        case .monthly: return "Monthly"
        case .yearly: return "Yearly"
        case .customDays: return "Custom Days"
        }
    }

    func badgeLabel(customDays: Int) -> String? {
        switch self {
        case .none: return nil
        case .daily: return "Daily"
        case .weekly: return "Weekly"
        case .biweekly: return "Biweekly"
        case .monthly: return "Monthly"
        case .yearly: return "Yearly"
        case .customDays:
            let days = max(1, customDays)
            return days == 1 ? "Every Day" : "Every \(days)d"
        }
    }
}

nonisolated enum CountdownThemeColor: String, CaseIterable, Identifiable, Sendable {
    case orange
    case blue
    case indigo
    case green
    case teal
    case purple
    case red

    var id: String { rawValue }

    var displayName: String {
        rawValue.capitalized
    }

    var color: Color {
        switch self {
        case .orange: return .orange
        case .blue: return .blue
        case .indigo: return .indigo
        case .green: return .green
        case .teal: return .teal
        case .purple: return .purple
        case .red: return .red
        }
    }
}

enum CountdownSymbol {
    nonisolated static let all: [String] = [
        "hourglass",
        "timer",
        "calendar",
        "flag.checkered",
        "airplane",
        "gift.fill",
        "flame.fill",
        "star.fill",
        "heart.fill",
        "trophy.fill",
        "graduationcap.fill",
        "figure.run",
        "sun.max.fill",
        "party.popper.fill",
        "bell.fill",
        "briefcase.fill"
    ]
}

enum DurationUnit: String, CaseIterable, Identifiable, Sendable {
    case minutes
    case hours
    case days

    var id: String { rawValue }

    var displayName: String {
        rawValue.capitalized
    }

    nonisolated var minutesMultiplier: Int {
        switch self {
        case .minutes: return 1
        case .hours: return 60
        case .days: return 1440
        }
    }
}

enum DisplayUnitStyle: String, CaseIterable, Identifiable, Sendable {
    case auto
    case daysOnly
    case weeksAndDays
    case monthsAndDays
    case totalHours

    nonisolated var id: String { rawValue }

    nonisolated var displayName: String {
        switch self {
        case .auto: return "Auto (Detailed)"
        case .daysOnly: return "Total Days"
        case .weeksAndDays: return "Weeks & Days"
        case .monthsAndDays: return "Months & Days"
        case .totalHours: return "Total Hours"
        }
    }

    nonisolated var shortLabel: String {
        switch self {
        case .auto: return "Auto"
        case .daysOnly: return "Days"
        case .weeksAndDays: return "Weeks"
        case .monthsAndDays: return "Months"
        case .totalHours: return "Hours"
        }
    }

    nonisolated var nextStyle: DisplayUnitStyle {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .auto }
        return all[(idx + 1) % all.count]
    }
}

/// Bitmask over Gregorian weekdays where bit 0 = Sunday (`Calendar.weekday == 1`) through bit 6 = Saturday (`weekday == 7`).
enum WeekdayMask: Sendable {
    nonisolated static let allDays: Int = 0b1111111
    nonisolated static let weekdays: Int = 0b0111110 // Mon–Fri
    nonisolated static let weekends: Int = 0b1000001 // Sun & Sat

    nonisolated static let orderedWeekdays: [(weekday: Int, narrow: String, short: String)] = [
        (1, "S", "Sun"),
        (2, "M", "Mon"),
        (3, "T", "Tue"),
        (4, "W", "Wed"),
        (5, "T", "Thu"),
        (6, "F", "Fri"),
        (7, "S", "Sat")
    ]

    nonisolated static func normalized(_ mask: Int) -> Int {
        let masked = mask & allDays
        return masked == 0 ? allDays : masked
    }

    nonisolated static func isActive(weekday: Int, in mask: Int) -> Bool {
        guard (1...7).contains(weekday) else { return true }
        let safeMask = normalized(mask)
        return (safeMask & (1 << (weekday - 1))) != 0
    }

    nonisolated static func isActive(date: Date, in mask: Int, calendar: Calendar = .current) -> Bool {
        let weekday = calendar.component(.weekday, from: date)
        return isActive(weekday: weekday, in: mask)
    }

    /// Toggles `weekday` (1 = Sun ... 7 = Sat), preventing the user from leaving zero active days.
    nonisolated static func toggling(weekday: Int, in mask: Int) -> Int {
        guard (1...7).contains(weekday) else { return normalized(mask) }
        let safeMask = normalized(mask)
        let bit = 1 << (weekday - 1)
        let toggled = safeMask ^ bit
        return toggled == 0 ? safeMask : toggled
    }

    nonisolated static func summaryLabel(for mask: Int) -> String {
        let safeMask = normalized(mask)
        if safeMask == allDays { return "Every Day" }
        if safeMask == weekdays { return "Weekdays" }
        if safeMask == weekends { return "Weekends" }
        let names = orderedWeekdays
            .filter { isActive(weekday: $0.weekday, in: safeMask) }
            .map(\.short)
        return names.joined(separator: ", ")
    }
}

enum AlertLeadPreset: String, CaseIterable, Identifiable, Sendable {
    case none
    case fifteenMinutes
    case thirtyMinutes
    case oneHour
    case oneDay
    case threeDays
    case oneWeek
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .none: return "None"
        case .fifteenMinutes: return "15 Minutes Before"
        case .thirtyMinutes: return "30 Minutes Before"
        case .oneHour: return "1 Hour Before"
        case .oneDay: return "1 Day Before"
        case .threeDays: return "3 Days Before"
        case .oneWeek: return "1 Week Before"
        case .custom: return "Custom…"
        }
    }

    var fixedMinutes: Int? {
        switch self {
        case .none: return 0
        case .fifteenMinutes: return 15
        case .thirtyMinutes: return 30
        case .oneHour: return 60
        case .oneDay: return 1440
        case .threeDays: return 4320
        case .oneWeek: return 10080
        case .custom: return nil
        }
    }

    static func from(minutes: Int) -> AlertLeadPreset {
        for preset in Self.allCases {
            if let fixed = preset.fixedMinutes, fixed == minutes {
                return preset
            }
        }
        return .custom
    }
}

// MARK: - SwiftData Model

@Model
final class CountdownItem {
    var id: UUID = UUID()
    var title: String = ""
    var notes: String = ""
    var modeRaw: String = CountdownMode.countdown.rawValue
    var startDate: Date = Date()
    var targetDate: Date = Date()
    var hasTargetDate: Bool = true
    var isAllDay: Bool = false
    var repeatRuleRaw: String = RepeatRule.none.rawValue
    var customRepeatDays: Int = 7
    var alertsEnabled: Bool = false
    var alertAtCompletion: Bool = true
    var alertLeadMinutes: Int = 0
    var completedDayKeys: [String] = []
    var frozenDayKeys: [String] = []
    var activeWeekdaysMask: Int = WeekdayMask.allDays
    var displayUnitRaw: String = DisplayUnitStyle.auto.rawValue
    var dailyReminderHour: Int = 20
    var dailyReminderMinute: Int = 0
    var colorToken: String = CountdownThemeColor.orange.rawValue
    var symbolName: String = "⏳"
    var isPinned: Bool = false
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        mode: CountdownMode = .countdown,
        startDate: Date = Date(),
        targetDate: Date = Date(),
        hasTargetDate: Bool = true,
        isAllDay: Bool = false,
        repeatRule: RepeatRule = .none,
        customRepeatDays: Int = 7,
        alertsEnabled: Bool = false,
        alertAtCompletion: Bool = true,
        alertLeadMinutes: Int = 0,
        completedDayKeys: [String] = [],
        frozenDayKeys: [String] = [],
        activeWeekdaysMask: Int = WeekdayMask.allDays,
        displayUnitStyle: DisplayUnitStyle = .auto,
        dailyReminderHour: Int = 20,
        dailyReminderMinute: Int = 0,
        colorTheme: CountdownThemeColor = .orange,
        symbolName: String = "⏳",
        isPinned: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.modeRaw = mode.rawValue
        self.startDate = startDate
        self.targetDate = targetDate
        self.hasTargetDate = (mode == .countdown) ? true : hasTargetDate
        self.isAllDay = (mode == .streak) ? true : isAllDay
        self.repeatRuleRaw = (mode == .streak) ? RepeatRule.none.rawValue : repeatRule.rawValue
        self.customRepeatDays = TallyMath.clamp(customRepeatDays, min: 1, max: 3650)
        self.alertsEnabled = alertsEnabled
        self.alertAtCompletion = alertAtCompletion
        self.alertLeadMinutes = TallyMath.clamp(alertLeadMinutes, min: 0, max: 525_600)
        let cleanCompleted = Set(completedDayKeys)
        let cleanFrozen = Set(frozenDayKeys).subtracting(cleanCompleted)
        self.completedDayKeys = cleanCompleted.sorted()
        self.frozenDayKeys = cleanFrozen.sorted()
        self.activeWeekdaysMask = WeekdayMask.normalized(activeWeekdaysMask)
        self.displayUnitRaw = displayUnitStyle.rawValue
        self.dailyReminderHour = TallyMath.clamp(dailyReminderHour, min: 0, max: 23)
        self.dailyReminderMinute = TallyMath.clamp(dailyReminderMinute, min: 0, max: 59)
        self.colorToken = colorTheme.rawValue
        self.symbolName = symbolName
        self.isPinned = isPinned
        self.createdAt = createdAt
    }

    var mode: CountdownMode {
        get { CountdownMode(rawValue: modeRaw) ?? .countdown }
        set {
            modeRaw = newValue.rawValue
            if newValue == .countdown {
                hasTargetDate = true
            } else if newValue == .streak {
                isAllDay = true
                repeatRuleRaw = RepeatRule.none.rawValue
            }
        }
    }

    var repeatRule: RepeatRule {
        get { RepeatRule(rawValue: repeatRuleRaw) ?? .none }
        set { repeatRuleRaw = newValue.rawValue }
    }

    var colorTheme: CountdownThemeColor {
        get { CountdownThemeColor(rawValue: colorToken) ?? .orange }
        set { colorToken = newValue.rawValue }
    }

    var displayUnitStyle: DisplayUnitStyle {
        get { DisplayUnitStyle(rawValue: displayUnitRaw) ?? .auto }
        set { displayUnitRaw = newValue.rawValue }
    }

    var valueSnapshot: CountdownItemValue {
        CountdownItemValue(
            id: id,
            title: title,
            mode: mode,
            startDate: startDate,
            targetDate: targetDate,
            hasTargetDate: mode == .countdown ? true : hasTargetDate,
            isAllDay: mode == .streak ? true : isAllDay,
            repeatRule: mode == .streak ? .none : repeatRule,
            customRepeatDays: customRepeatDays,
            alertsEnabled: alertsEnabled,
            alertAtCompletion: alertAtCompletion,
            alertLeadMinutes: alertLeadMinutes,
            completedDayKeys: completedDayKeys,
            frozenDayKeys: frozenDayKeys,
            activeWeekdaysMask: WeekdayMask.normalized(activeWeekdaysMask),
            displayUnitStyle: displayUnitStyle,
            dailyReminderHour: dailyReminderHour,
            dailyReminderMinute: dailyReminderMinute
        )
    }

    func snapshot(at now: Date, calendar: Calendar = .current) -> CountdownSnapshot {
        CountdownCalculator.snapshot(for: valueSnapshot, at: now, calendar: calendar)
    }

    func streakSnapshot(at now: Date, calendar: Calendar = .current) -> StreakSnapshot {
        CountdownCalculator.streakSnapshot(for: valueSnapshot, at: now, calendar: calendar)
    }

    func isCompleted(on date: Date, calendar: Calendar = .current) -> Bool {
        let key = CountdownCalculator.dayKey(for: date, calendar: calendar)
        return completedDayKeys.contains(key)
    }

    func isFrozen(on date: Date, calendar: Calendar = .current) -> Bool {
        let key = CountdownCalculator.dayKey(for: date, calendar: calendar)
        return frozenDayKeys.contains(key)
    }

    /// Toggles streak completion for `date` only if `date` falls within `startDate...today`.
    /// Checking in a frozen day automatically unfreezes it.
    /// Returns `true` if `completedDayKeys` changed.
    @discardableResult
    func toggleCompletion(on date: Date, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard mode == .streak else { return false }
        let day = calendar.startOfDay(for: date)
        let startDay = calendar.startOfDay(for: startDate)
        let today = calendar.startOfDay(for: now)
        guard day >= startDay && day <= today else { return false }

        let key = CountdownCalculator.dayKey(for: day, calendar: calendar)
        var completed = Set(completedDayKeys)
        var frozen = Set(frozenDayKeys)
        if completed.contains(key) {
            completed.remove(key)
        } else {
            completed.insert(key)
            frozen.remove(key)
        }
        completedDayKeys = completed.sorted()
        frozenDayKeys = frozen.sorted()
        return true
    }

    /// Toggles a Freeze/Rest day for `date` within `startDate...today`.
    /// Freezing a completed day removes its completion so the day preserves the streak without inflating the count.
    /// Returns `true` if `frozenDayKeys` changed.
    @discardableResult
    func toggleFreeze(on date: Date, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard mode == .streak else { return false }
        let day = calendar.startOfDay(for: date)
        let startDay = calendar.startOfDay(for: startDate)
        let today = calendar.startOfDay(for: now)
        guard day >= startDay && day <= today else { return false }

        let key = CountdownCalculator.dayKey(for: day, calendar: calendar)
        var frozen = Set(frozenDayKeys)
        var completed = Set(completedDayKeys)
        if frozen.contains(key) {
            frozen.remove(key)
        } else {
            frozen.insert(key)
            completed.remove(key)
        }
        frozenDayKeys = frozen.sorted()
        completedDayKeys = completed.sorted()
        return true
    }

    /// Advances a repeating item past `now` when its current cycle has elapsed.
    /// Returns `true` if the item's dates were updated.
    @discardableResult
    func advanceIfRepeatingPast(_ now: Date, calendar: Calendar = .current) -> Bool {
        guard mode != .streak, repeatRule != .none, (mode == .countdown || hasTargetDate) else {
            return false
        }
        guard let next = CountdownCalculator.rolloverDates(
            startDate: startDate,
            targetDate: targetDate,
            isAllDay: isAllDay,
            repeatRule: repeatRule,
            customRepeatDays: customRepeatDays,
            now: now,
            calendar: calendar
        ) else {
            return false
        }
        startDate = next.startDate
        targetDate = next.targetDate
        return true
    }

    /// Restarts the item from `now`, preserving the previous cycle's duration when a target date is active.
    func restartCycle(from now: Date = Date(), calendar: Calendar = .current) {
        if mode == .streak {
            let today = calendar.startOfDay(for: now)
            let oldStart = calendar.startOfDay(for: startDate)
            let oldTarget = calendar.startOfDay(for: targetDate)
            let previousGoalDays = max(1, (calendar.dateComponents([.day], from: oldStart, to: oldTarget).day ?? 29) + 1)
            startDate = today
            if hasTargetDate {
                targetDate = calendar.date(byAdding: .day, value: previousGoalDays - 1, to: today) ?? today
            } else {
                targetDate = today
            }
            completedDayKeys = []
            frozenDayKeys = []
            return
        }

        let baseStart = isAllDay ? calendar.startOfDay(for: now) : now
        if mode == .countup && !hasTargetDate {
            startDate = baseStart
            targetDate = baseStart
            return
        }

        let currentStart = isAllDay ? calendar.startOfDay(for: startDate) : startDate
        let currentTarget = isAllDay ? calendar.startOfDay(for: targetDate) : targetDate
        let previousSpan = currentTarget.timeIntervalSince(currentStart)

        startDate = baseStart
        if repeatRule != .none {
            targetDate = CountdownCalculator.advanceDate(
                baseStart,
                by: repeatRule,
                customRepeatDays: customRepeatDays,
                steps: 1,
                calendar: calendar
            )
        } else if previousSpan > 60 {
            targetDate = baseStart.addingTimeInterval(previousSpan)
        } else {
            targetDate = calendar.date(byAdding: .day, value: 1, to: baseStart) ?? baseStart.addingTimeInterval(86_400)
        }
    }
}

// MARK: - Pure Value Snapshot & Calculation Engine

struct CountdownItemValue: Sendable, Equatable {
    let id: UUID
    let title: String
    let mode: CountdownMode
    let startDate: Date
    let targetDate: Date
    let hasTargetDate: Bool
    let isAllDay: Bool
    let repeatRule: RepeatRule
    let customRepeatDays: Int
    let alertsEnabled: Bool
    let alertAtCompletion: Bool
    let alertLeadMinutes: Int
    let completedDayKeys: [String]
    let frozenDayKeys: [String]
    let activeWeekdaysMask: Int
    let displayUnitStyle: DisplayUnitStyle
    let dailyReminderHour: Int
    let dailyReminderMinute: Int

    nonisolated init(
        id: UUID,
        title: String,
        mode: CountdownMode,
        startDate: Date,
        targetDate: Date,
        hasTargetDate: Bool,
        isAllDay: Bool,
        repeatRule: RepeatRule,
        customRepeatDays: Int,
        alertsEnabled: Bool,
        alertAtCompletion: Bool,
        alertLeadMinutes: Int,
        completedDayKeys: [String] = [],
        frozenDayKeys: [String] = [],
        activeWeekdaysMask: Int = WeekdayMask.allDays,
        displayUnitStyle: DisplayUnitStyle = .auto,
        dailyReminderHour: Int = 20,
        dailyReminderMinute: Int = 0
    ) {
        self.id = id
        self.title = title
        self.mode = mode
        self.startDate = startDate
        self.targetDate = targetDate
        self.hasTargetDate = hasTargetDate
        self.isAllDay = isAllDay
        self.repeatRule = repeatRule
        self.customRepeatDays = customRepeatDays
        self.alertsEnabled = alertsEnabled
        self.alertAtCompletion = alertAtCompletion
        self.alertLeadMinutes = alertLeadMinutes
        self.completedDayKeys = completedDayKeys
        self.frozenDayKeys = frozenDayKeys
        self.activeWeekdaysMask = WeekdayMask.normalized(activeWeekdaysMask)
        self.displayUnitStyle = displayUnitStyle
        self.dailyReminderHour = dailyReminderHour
        self.dailyReminderMinute = dailyReminderMinute
    }
}

struct StreakDayStatus: Identifiable, Equatable, Sendable {
    let id: String
    let date: Date
    let isCompleted: Bool
    let isFrozen: Bool
    let isScheduledRestDay: Bool
    let isToday: Bool
    let isEditable: Bool
}

struct StreakSnapshot: Equatable, Sendable {
    let startDay: Date
    let endDay: Date?
    let today: Date
    let isCompletedToday: Bool
    let isFrozenToday: Bool
    let isTodayRestDay: Bool
    let currentStreak: Int
    let longestStreak: Int
    let totalCompletedDays: Int
    let totalFrozenDays: Int
    let completionRate: Double
    let activeWeekdaysMask: Int
    let goalDays: Int?
    let progress: Double?
    let isComplete: Bool
    let recentSevenDays: [StreakDayStatus]
    let heatmapDays: [StreakDayStatus]

    nonisolated var primaryHeadline: String {
        if let goalDays, goalDays > 0 {
            if isComplete {
                return "Goal Reached (\(goalDays)d)"
            }
            return "\(currentStreak) / \(goalDays) \(goalDays == 1 ? "Day" : "Days")"
        }
        return currentStreak == 1 ? "1 Day Streak" : "\(currentStreak) Day Streak"
    }
}

struct CountdownDurationBreakdown: Equatable, Sendable {
    let totalSeconds: Int
    let days: Int
    let hours: Int
    let minutes: Int
    let seconds: Int

    nonisolated init(totalSeconds: Int) {
        let clamped = max(0, totalSeconds)
        self.totalSeconds = clamped
        self.days = clamped / 86_400
        let afterDays = clamped % 86_400
        self.hours = afterDays / 3_600
        let afterHours = afterDays % 3_600
        self.minutes = afterHours / 60
        self.seconds = afterHours % 60
    }

    nonisolated func formattedCompact(isAllDay: Bool) -> String {
        if isAllDay {
            if days == 0 {
                return hours > 0 || minutes > 0 ? "< 1 Day" : "Today"
            }
            return days == 1 ? "1 Day" : "\(days) Days"
        }

        if days > 0 {
            return "\(days)d \(hours)h \(minutes)m"
        }
        if hours > 0 {
            return "\(hours)h \(minutes)m \(seconds)s"
        }
        if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        }
        return "\(seconds)s"
    }

    nonisolated func formatted(
        style: DisplayUnitStyle,
        isAllDay: Bool,
        monthsComponent: Int = 0,
        daysAfterMonths: Int = 0
    ) -> String {
        switch style {
        case .auto:
            return formattedCompact(isAllDay: isAllDay)
        case .daysOnly:
            if days == 0 {
                return totalSeconds == 0 ? "0 Days" : "< 1 Day"
            }
            return days == 1 ? "1 Day" : "\(days) Days"
        case .weeksAndDays:
            let weeks = days / 7
            let remDays = days % 7
            if weeks == 0 {
                if days == 0 {
                    return totalSeconds == 0 ? "0 Days" : (isAllDay ? "< 1 Day" : "\(hours)h \(minutes)m")
                }
                return days == 1 ? "1 Day" : "\(days) Days"
            }
            return remDays == 0
                ? (weeks == 1 ? "1 Week" : "\(weeks) Weeks")
                : "\(weeks)w \(remDays)d"
        case .monthsAndDays:
            if monthsComponent == 0 {
                if days == 0 {
                    return totalSeconds == 0 ? "0 Days" : (isAllDay ? "< 1 Day" : "\(hours)h \(minutes)m")
                }
                return days == 1 ? "1 Day" : "\(days) Days"
            }
            return daysAfterMonths == 0
                ? (monthsComponent == 1 ? "1 Month" : "\(monthsComponent) Months")
                : "\(monthsComponent)mo \(daysAfterMonths)d"
        case .totalHours:
            let totalHrs = totalSeconds / 3_600
            if totalHrs == 0 {
                let mins = totalSeconds / 60
                return mins > 0 ? "\(mins) Min" : "\(seconds) Sec"
            }
            return totalHrs == 1 ? "1 Hour" : "\(totalHrs) Hours"
        }
    }
}

struct CountdownSnapshot: Equatable, Sendable {
    let mode: CountdownMode
    let isAllDay: Bool
    let isComplete: Bool
    let isUpcomingStart: Bool
    let hasGoal: Bool
    let displayUnitStyle: DisplayUnitStyle
    let effectiveStartDate: Date
    let effectiveTargetDate: Date?
    let primaryBreakdown: CountdownDurationBreakdown
    let monthsComponent: Int
    let daysAfterMonths: Int
    let remainingToGoal: CountdownDurationBreakdown?
    let progress: Double?
    let elapsedDaysCount: Int
    let totalGoalDays: Int?
    let streak: StreakSnapshot?

    nonisolated var primaryHeadline: String {
        switch mode {
        case .countdown:
            if isComplete {
                return isAllDay ? "Today / Reached" : "Reached!"
            }
            return primaryBreakdown.formatted(
                style: displayUnitStyle,
                isAllDay: isAllDay,
                monthsComponent: monthsComponent,
                daysAfterMonths: daysAfterMonths
            )
        case .countup:
            if isUpcomingStart {
                return "Starts in \(primaryBreakdown.formatted(style: displayUnitStyle, isAllDay: isAllDay, monthsComponent: monthsComponent, daysAfterMonths: daysAfterMonths))"
            }
            if hasGoal, let goalDays = totalGoalDays, goalDays > 0 {
                if isComplete {
                    return "Completed (\(goalDays)d)"
                }
                if isAllDay && displayUnitStyle == .auto {
                    let displayDay = min(elapsedDaysCount + 1, goalDays)
                    return "Day \(displayDay) of \(goalDays)"
                }
            }
            return primaryBreakdown.formatted(
                style: displayUnitStyle,
                isAllDay: isAllDay,
                monthsComponent: monthsComponent,
                daysAfterMonths: daysAfterMonths
            )
        case .streak:
            return streak?.primaryHeadline ?? "0 Day Streak"
        }
    }
}

struct ScheduledAlert: Equatable, Sendable {
    enum Kind: String, Sendable {
        case lead
        case completion
        case dailyReminder
    }

    let identifier: String
    let kind: Kind
    let fireDate: Date
    let title: String
    let body: String
}

struct ScheduledDailyReminder: Equatable, Sendable {
    let identifier: String
    let hour: Int
    let minute: Int
    let title: String
    let body: String
}

enum CountdownCalculator: Sendable {
    nonisolated static let maxLeadMinutes = 525_600 // 365 days

    nonisolated static func notificationPrefix(for itemID: UUID) -> String {
        "tally-count-\(itemID.uuidString)-"
    }

    nonisolated static func notificationIdentifier(for itemID: UUID, kind: ScheduledAlert.Kind) -> String {
        "\(notificationPrefix(for: itemID))\(kind.rawValue)"
    }

    nonisolated static func streakReminderIdentifier(for itemID: UUID, dayKey: String) -> String {
        "\(notificationPrefix(for: itemID))streak-\(dayKey)"
    }

    nonisolated static func allNotificationIdentifiers(for itemID: UUID) -> [String] {
        [
            notificationIdentifier(for: itemID, kind: .lead),
            notificationIdentifier(for: itemID, kind: .completion),
            notificationIdentifier(for: itemID, kind: .dailyReminder)
        ]
    }

    nonisolated static func normalizeDate(_ date: Date, isAllDay: Bool, calendar: Calendar = .current) -> Date {
        isAllDay ? calendar.startOfDay(for: date) : date
    }

    /// DST-safe duration addition (uses calendar `.day` addition when `unit == .days`).
    nonisolated static func addDuration(
        amount: Int,
        unit: DurationUnit,
        to baseDate: Date,
        isAllDay: Bool,
        calendar: Calendar = .current
    ) -> Date {
        let clamped = max(1, amount)
        let normalizedBase = normalizeDate(baseDate, isAllDay: isAllDay, calendar: calendar)
        let computed: Date
        switch unit {
        case .days:
            computed = calendar.date(byAdding: .day, value: clamped, to: normalizedBase) ?? normalizedBase
        case .hours:
            computed = calendar.date(byAdding: .hour, value: clamped, to: normalizedBase) ?? normalizedBase
        case .minutes:
            computed = calendar.date(byAdding: .minute, value: clamped, to: normalizedBase) ?? normalizedBase
        }
        return normalizeDate(computed, isAllDay: isAllDay, calendar: calendar)
    }

    /// Formats a progress ratio (`0.0...1.0`) accurately without hiding early progress at `0%`
    /// or falsely rounding `99.6%` to `100%` before completion.
    nonisolated static func formatProgressPercent(_ progress: Double, isComplete: Bool) -> String {
        if isComplete || progress >= 1.0 {
            return "100%"
        }
        let clamped = min(max(progress, 0.0), 0.9999)
        if clamped <= 0.0 {
            return "0%"
        }
        let pct = clamped * 100.0
        if pct < 0.1 {
            return "< 0.1%"
        }
        if pct < 10.0 {
            let tenths = floor(pct * 10.0) / 10.0
            if tenths.truncatingRemainder(dividingBy: 1.0) == 0 {
                return "\(Int(tenths))%"
            }
            return String(format: "%.1f%%", tenths)
        }
        return "\(min(99, Int(floor(pct))))%"
    }

    // MARK: - Day Keys (Timezone & DST-Safe Calendar Dates)

    nonisolated static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 1970
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    nonisolated static func date(fromDayKey key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]) else {
            return nil
        }
        var comps = DateComponents()
        comps.calendar = calendar
        comps.timeZone = calendar.timeZone
        comps.year = year
        comps.month = month
        comps.day = day
        return calendar.date(from: comps)
    }

    // MARK: - Streak Snapshot Calculation

    nonisolated static func streakSnapshot(
        for item: CountdownItemValue,
        at now: Date,
        calendar: Calendar = .current
    ) -> StreakSnapshot {
        let startDay = calendar.startOfDay(for: item.startDate)
        let today = calendar.startOfDay(for: now)
        let endDay: Date? = item.hasTargetDate ? calendar.startOfDay(for: item.targetDate) : nil
        let mask = WeekdayMask.normalized(item.activeWeekdaysMask)

        let goalDays: Int?
        if let endDay {
            let diff = calendar.dateComponents([.day], from: startDay, to: endDay).day ?? 0
            goalDays = max(1, diff + 1) // Inclusive day count (e.g. Nov 1..Nov 30 = 30 days)
        } else {
            goalDays = nil
        }

        // Keep only valid dates within startDay...today
        let validDates: Set<Date> = Set(
            item.completedDayKeys.compactMap { key -> Date? in
                guard let parsed = date(fromDayKey: key, calendar: calendar) else { return nil }
                let normalized = calendar.startOfDay(for: parsed)
                guard normalized >= startDay && normalized <= today else { return nil }
                return normalized
            }
        )

        let validFrozenDates: Set<Date> = Set(
            item.frozenDayKeys.compactMap { key -> Date? in
                guard let parsed = date(fromDayKey: key, calendar: calendar) else { return nil }
                let normalized = calendar.startOfDay(for: parsed)
                guard normalized >= startDay && normalized <= today, !validDates.contains(normalized) else {
                    return nil
                }
                return normalized
            }
        )

        let isCompletedToday = validDates.contains(today)
        let isFrozenToday = validFrozenDates.contains(today)
        let isTodayRestDay = !WeekdayMask.isActive(date: today, in: mask, calendar: calendar)

        // Current consecutive streak:
        // - Completed day (even on a scheduled rest day) adds +1
        // - Frozen day or scheduled rest day bridges without resetting or inflating the count
        // - Uncompleted, non-frozen active weekday strictly before today breaks the streak
        var currentStreak = 0
        if today >= startDay {
            var cursor = today
            while cursor >= startDay {
                if validDates.contains(cursor) {
                    currentStreak += 1
                } else if validFrozenDates.contains(cursor)
                    || !WeekdayMask.isActive(date: cursor, in: mask, calendar: calendar)
                    || calendar.isDate(cursor, inSameDayAs: today) {
                    // Today still has time left, or day is frozen/rest -> bridge safely
                } else {
                    break
                }
                guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
                cursor = prev
            }
        }

        // Walk forward from startDay...today for longest streak and completion rate
        var longestStreak = 0
        var run = 0
        var elapsedActiveNonFrozenDays = 0
        var completedActiveDays = 0

        if today >= startDay {
            var cursor = startDay
            while cursor <= today {
                let completed = validDates.contains(cursor)
                let frozen = validFrozenDates.contains(cursor)
                let isActive = WeekdayMask.isActive(date: cursor, in: mask, calendar: calendar)

                if completed {
                    run += 1
                    longestStreak = max(longestStreak, run)
                    if isActive {
                        completedActiveDays += 1
                        elapsedActiveNonFrozenDays += 1
                    }
                } else if frozen || !isActive {
                    // Bridge: preserves run without adding to streak or penalizing completion rate
                } else {
                    run = 0
                    elapsedActiveNonFrozenDays += 1
                }

                guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
                cursor = next
            }
        }

        let completionRate: Double
        if elapsedActiveNonFrozenDays > 0 {
            completionRate = min(max(Double(completedActiveDays) / Double(elapsedActiveNonFrozenDays), 0.0), 1.0)
        } else {
            completionRate = validDates.isEmpty ? 0.0 : 1.0
        }

        // Progress is based on current consecutive streak / goalDays
        let progress: Double?
        let isComplete: Bool
        if let goalDays, goalDays > 0 {
            let ratio = min(max(Double(currentStreak) / Double(goalDays), 0.0), 1.0)
            progress = ratio
            isComplete = currentStreak >= goalDays
        } else {
            progress = nil
            isComplete = false
        }

        func makeStatus(for day: Date) -> StreakDayStatus {
            let normalized = calendar.startOfDay(for: day)
            return StreakDayStatus(
                id: dayKey(for: normalized, calendar: calendar),
                date: normalized,
                isCompleted: validDates.contains(normalized),
                isFrozen: validFrozenDates.contains(normalized),
                isScheduledRestDay: !WeekdayMask.isActive(date: normalized, in: mask, calendar: calendar),
                isToday: calendar.isDate(normalized, inSameDayAs: today),
                isEditable: normalized >= startDay && normalized <= today
            )
        }

        // Last 7 days ending today for quick card visualization
        var recent: [StreakDayStatus] = []
        for offset in stride(from: -6, through: 0, by: 1) {
            if let day = calendar.date(byAdding: .day, value: offset, to: today) {
                recent.append(makeStatus(for: day))
            }
        }

        // 12-week (84-day) GitHub-style heatmap aligned to end on the Saturday of today's week
        let todayWeekday = calendar.component(.weekday, from: today) // 1 = Sun ... 7 = Sat
        let daysUntilSaturday = max(0, 7 - todayWeekday)
        let gridEnd = calendar.date(byAdding: .day, value: daysUntilSaturday, to: today) ?? today
        let gridStart = calendar.date(byAdding: .day, value: -83, to: gridEnd) ?? today
        var heatmap: [StreakDayStatus] = []
        heatmap.reserveCapacity(84)
        for offset in 0..<84 {
            if let day = calendar.date(byAdding: .day, value: offset, to: gridStart) {
                heatmap.append(makeStatus(for: day))
            }
        }

        return StreakSnapshot(
            startDay: startDay,
            endDay: endDay,
            today: today,
            isCompletedToday: isCompletedToday,
            isFrozenToday: isFrozenToday,
            isTodayRestDay: isTodayRestDay,
            currentStreak: currentStreak,
            longestStreak: longestStreak,
            totalCompletedDays: validDates.count,
            totalFrozenDays: validFrozenDates.count,
            completionRate: completionRate,
            activeWeekdaysMask: mask,
            goalDays: goalDays,
            progress: progress,
            isComplete: isComplete,
            recentSevenDays: recent,
            heatmapDays: heatmap
        )
    }

    // MARK: - Recurrence & Countdown/Countup Snapshot

    nonisolated static func advanceDate(
        _ date: Date,
        by rule: RepeatRule,
        customRepeatDays: Int,
        steps: Int = 1,
        calendar: Calendar = .current
    ) -> Date {
        guard steps > 0 else { return date }
        switch rule {
        case .none:
            return date
        case .daily:
            return calendar.date(byAdding: .day, value: steps, to: date) ?? date
        case .weekly:
            return calendar.date(byAdding: .day, value: TallyMath.multiply(7, steps), to: date) ?? date
        case .biweekly:
            return calendar.date(byAdding: .day, value: TallyMath.multiply(14, steps), to: date) ?? date
        case .monthly:
            return calendar.date(byAdding: .month, value: steps, to: date) ?? date
        case .yearly:
            return calendar.date(byAdding: .year, value: steps, to: date) ?? date
        case .customDays:
            let interval = max(1, customRepeatDays)
            return calendar.date(byAdding: .day, value: TallyMath.multiply(interval, steps), to: date) ?? date
        }
    }

    /// Computes the next future `(startDate, targetDate)` pair for a repeating item if its target has passed `now`.
    /// Uses O(1) calendar jumps so arbitrarily old dates never stall.
    nonisolated static func rolloverDates(
        startDate: Date,
        targetDate: Date,
        isAllDay: Bool,
        repeatRule: RepeatRule,
        customRepeatDays: Int,
        now: Date,
        calendar: Calendar = .current
    ) -> (startDate: Date, targetDate: Date)? {
        guard repeatRule != .none else { return nil }

        let effectiveTarget = normalizeDate(targetDate, isAllDay: isAllDay, calendar: calendar)
        guard effectiveTarget <= now else { return nil }

        let effectiveStart = normalizeDate(startDate, isAllDay: isAllDay, calendar: calendar)
        let preservedSpan = effectiveTarget.timeIntervalSince(effectiveStart)

        let steps: Int
        switch repeatRule {
        case .none:
            return nil
        case .daily, .weekly, .biweekly, .customDays:
            let intervalDays: Int
            switch repeatRule {
            case .daily: intervalDays = 1
            case .weekly: intervalDays = 7
            case .biweekly: intervalDays = 14
            case .customDays: intervalDays = max(1, customRepeatDays)
            default: intervalDays = 1
            }
            let elapsedDays = max(0, calendar.dateComponents([.day], from: effectiveTarget, to: now).day ?? 0)
            steps = (elapsedDays / intervalDays) + 1
        case .monthly:
            let elapsedMonths = max(0, calendar.dateComponents([.month], from: effectiveTarget, to: now).month ?? 0)
            steps = elapsedMonths + 1
        case .yearly:
            let elapsedYears = max(0, calendar.dateComponents([.year], from: effectiveTarget, to: now).year ?? 0)
            steps = elapsedYears + 1
        }

        var currentStep = max(1, steps)
        var candidateTarget = advanceDate(
            effectiveTarget,
            by: repeatRule,
            customRepeatDays: customRepeatDays,
            steps: currentStep,
            calendar: calendar
        )

        var guardIterations = 0
        while candidateTarget <= now && guardIterations < 4 {
            currentStep += 1
            candidateTarget = advanceDate(
                effectiveTarget,
                by: repeatRule,
                customRepeatDays: customRepeatDays,
                steps: currentStep,
                calendar: calendar
            )
            guardIterations += 1
        }

        let previousTarget = advanceDate(
            effectiveTarget,
            by: repeatRule,
            customRepeatDays: customRepeatDays,
            steps: currentStep - 1,
            calendar: calendar
        )

        let newStart: Date
        if preservedSpan > 0 && preservedSpan < candidateTarget.timeIntervalSince(previousTarget) {
            newStart = normalizeDate(candidateTarget.addingTimeInterval(-preservedSpan), isAllDay: isAllDay, calendar: calendar)
        } else {
            newStart = normalizeDate(previousTarget, isAllDay: isAllDay, calendar: calendar)
        }

        return (startDate: newStart, targetDate: normalizeDate(candidateTarget, isAllDay: isAllDay, calendar: calendar))
    }

    nonisolated static func snapshot(
        for item: CountdownItemValue,
        at now: Date,
        calendar: Calendar = .current
    ) -> CountdownSnapshot {
        let effectiveStart = normalizeDate(item.startDate, isAllDay: item.isAllDay, calendar: calendar)
        let hasGoal = (item.mode == .countdown) || item.hasTargetDate
        let effectiveTarget = hasGoal ? normalizeDate(item.targetDate, isAllDay: item.isAllDay, calendar: calendar) : nil

        switch item.mode {
        case .countdown:
            let target = effectiveTarget ?? effectiveStart
            let remainingInterval = target.timeIntervalSince(now)
            let isComplete = remainingInterval <= 0
            let remainingSeconds = isComplete ? 0 : Int(ceil(remainingInterval))
            let breakdown = CountdownDurationBreakdown(totalSeconds: remainingSeconds)

            let totalSpan = target.timeIntervalSince(effectiveStart)
            let progress: Double?
            if totalSpan > 0 {
                let elapsed = now.timeIntervalSince(effectiveStart)
                progress = min(max(elapsed / totalSpan, 0.0), 1.0)
            } else {
                progress = isComplete ? 1.0 : 0.0
            }

            let monthDay = isComplete
                ? (months: 0, days: 0)
                : calendarMonthsAndDays(from: now, to: target, calendar: calendar)

            return CountdownSnapshot(
                mode: .countdown,
                isAllDay: item.isAllDay,
                isComplete: isComplete,
                isUpcomingStart: false,
                hasGoal: true,
                displayUnitStyle: item.displayUnitStyle,
                effectiveStartDate: effectiveStart,
                effectiveTargetDate: target,
                primaryBreakdown: breakdown,
                monthsComponent: monthDay.months,
                daysAfterMonths: monthDay.days,
                remainingToGoal: breakdown,
                progress: progress,
                elapsedDaysCount: 0,
                totalGoalDays: totalSpan > 0 ? max(1, Int(round(totalSpan / 86_400))) : nil,
                streak: nil
            )

        case .countup:
            let elapsedInterval = now.timeIntervalSince(effectiveStart)
            if elapsedInterval < 0 {
                let untilStart = Int(ceil(-elapsedInterval))
                let goalDays: Int? = effectiveTarget.flatMap { target in
                    let span = target.timeIntervalSince(effectiveStart)
                    return span > 0 ? max(1, Int(round(span / 86_400))) : nil
                }
                let monthDay = calendarMonthsAndDays(from: now, to: effectiveStart, calendar: calendar)
                return CountdownSnapshot(
                    mode: .countup,
                    isAllDay: item.isAllDay,
                    isComplete: false,
                    isUpcomingStart: true,
                    hasGoal: hasGoal,
                    displayUnitStyle: item.displayUnitStyle,
                    effectiveStartDate: effectiveStart,
                    effectiveTargetDate: effectiveTarget,
                    primaryBreakdown: CountdownDurationBreakdown(totalSeconds: untilStart),
                    monthsComponent: monthDay.months,
                    daysAfterMonths: monthDay.days,
                    remainingToGoal: effectiveTarget.map {
                        CountdownDurationBreakdown(totalSeconds: max(0, Int(ceil($0.timeIntervalSince(now)))))
                    },
                    progress: hasGoal ? 0.0 : nil,
                    elapsedDaysCount: 0,
                    totalGoalDays: goalDays,
                    streak: nil
                )
            }

            let elapsedSeconds = Int(floor(elapsedInterval))
            let elapsedDays = max(0, calendar.dateComponents([.day], from: effectiveStart, to: now).day ?? (elapsedSeconds / 86_400))

            if let target = effectiveTarget, hasGoal {
                let totalSpan = target.timeIntervalSince(effectiveStart)
                let remainingInterval = target.timeIntervalSince(now)
                let isComplete = remainingInterval <= 0
                let clampedElapsedSeconds = isComplete && totalSpan > 0 ? Int(totalSpan) : elapsedSeconds
                let remainingBreakdown = CountdownDurationBreakdown(
                    totalSeconds: isComplete ? 0 : Int(ceil(remainingInterval))
                )
                let progress: Double = totalSpan > 0
                    ? min(max(elapsedInterval / totalSpan, 0.0), 1.0)
                    : (isComplete ? 1.0 : 0.0)
                let goalDays = totalSpan > 0 ? max(1, Int(round(totalSpan / 86_400))) : nil
                let elapsedEnd = isComplete ? target : now
                let monthDay = calendarMonthsAndDays(from: effectiveStart, to: elapsedEnd, calendar: calendar)

                return CountdownSnapshot(
                    mode: .countup,
                    isAllDay: item.isAllDay,
                    isComplete: isComplete,
                    isUpcomingStart: false,
                    hasGoal: true,
                    displayUnitStyle: item.displayUnitStyle,
                    effectiveStartDate: effectiveStart,
                    effectiveTargetDate: target,
                    primaryBreakdown: CountdownDurationBreakdown(totalSeconds: clampedElapsedSeconds),
                    monthsComponent: monthDay.months,
                    daysAfterMonths: monthDay.days,
                    remainingToGoal: remainingBreakdown,
                    progress: progress,
                    elapsedDaysCount: elapsedDays,
                    totalGoalDays: goalDays,
                    streak: nil
                )
            } else {
                let monthDay = calendarMonthsAndDays(from: effectiveStart, to: now, calendar: calendar)
                return CountdownSnapshot(
                    mode: .countup,
                    isAllDay: item.isAllDay,
                    isComplete: false,
                    isUpcomingStart: false,
                    hasGoal: false,
                    displayUnitStyle: item.displayUnitStyle,
                    effectiveStartDate: effectiveStart,
                    effectiveTargetDate: nil,
                    primaryBreakdown: CountdownDurationBreakdown(totalSeconds: elapsedSeconds),
                    monthsComponent: monthDay.months,
                    daysAfterMonths: monthDay.days,
                    remainingToGoal: nil,
                    progress: nil,
                    elapsedDaysCount: elapsedDays,
                    totalGoalDays: nil,
                    streak: nil
                )
            }

        case .streak:
            let streakSnap = streakSnapshot(for: item, at: now, calendar: calendar)
            let totalSeconds = streakSnap.currentStreak * 86_400
            return CountdownSnapshot(
                mode: .streak,
                isAllDay: true,
                isComplete: streakSnap.isComplete,
                isUpcomingStart: streakSnap.today < streakSnap.startDay,
                hasGoal: streakSnap.goalDays != nil,
                displayUnitStyle: .auto,
                effectiveStartDate: streakSnap.startDay,
                effectiveTargetDate: streakSnap.endDay,
                primaryBreakdown: CountdownDurationBreakdown(totalSeconds: totalSeconds),
                monthsComponent: 0,
                daysAfterMonths: streakSnap.currentStreak,
                remainingToGoal: streakSnap.goalDays.map { goal in
                    CountdownDurationBreakdown(totalSeconds: max(0, goal - streakSnap.currentStreak) * 86_400)
                },
                progress: streakSnap.progress,
                elapsedDaysCount: streakSnap.currentStreak,
                totalGoalDays: streakSnap.goalDays,
                streak: streakSnap
            )
        }
    }

    nonisolated static func calendarMonthsAndDays(
        from start: Date,
        to end: Date,
        calendar: Calendar = .current
    ) -> (months: Int, days: Int) {
        guard end > start else { return (0, 0) }
        let comps = calendar.dateComponents([.month, .day], from: start, to: end)
        return (max(0, comps.month ?? 0), max(0, comps.day ?? 0))
    }

    // MARK: - Alerts

    nonisolated static func scheduledAlerts(
        for item: CountdownItemValue,
        at now: Date,
        calendar: Calendar = .current
    ) -> [ScheduledAlert] {
        guard item.mode != .streak else { return [] }
        guard item.alertsEnabled else { return [] }
        guard item.mode == .countdown || item.hasTargetDate else { return [] }

        let target = normalizeDate(item.targetDate, isAllDay: item.isAllDay, calendar: calendar)
        let displayTitle = item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Tally: Count"
            : item.title.trimmingCharacters(in: .whitespacesAndNewlines)

        var alerts: [ScheduledAlert] = []

        if item.alertLeadMinutes > 0 {
            let leadSeconds = TimeInterval(min(item.alertLeadMinutes, maxLeadMinutes) * 60)
            let leadFireDate = target.addingTimeInterval(-leadSeconds)
            if leadFireDate > now {
                let leadDescription = formatLeadTime(minutes: item.alertLeadMinutes)
                let body = item.mode == .countdown
                    ? "\(displayTitle) is \(leadDescription) away."
                    : "\(displayTitle) reaches its goal in \(leadDescription)."
                alerts.append(
                    ScheduledAlert(
                        identifier: notificationIdentifier(for: item.id, kind: .lead),
                        kind: .lead,
                        fireDate: leadFireDate,
                        title: displayTitle,
                        body: body
                    )
                )
            }
        }

        if item.alertAtCompletion && target > now {
            let body = item.mode == .countdown
                ? "Your countdown for \(displayTitle) has arrived!"
                : "You reached your goal for \(displayTitle)!"
            alerts.append(
                ScheduledAlert(
                    identifier: notificationIdentifier(for: item.id, kind: .completion),
                    kind: .completion,
                    fireDate: target,
                    title: displayTitle,
                    body: body
                )
            )
        }

        return alerts
    }

    nonisolated static func dailyReminder(
        for item: CountdownItemValue,
        at now: Date,
        calendar: Calendar = .current
    ) -> ScheduledDailyReminder? {
        guard item.mode == .streak && item.alertsEnabled else { return nil }
        let snap = streakSnapshot(for: item, at: now, calendar: calendar)
        guard !snap.isComplete else { return nil }

        let displayTitle = item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Tally: Count"
            : item.title.trimmingCharacters(in: .whitespacesAndNewlines)

        return ScheduledDailyReminder(
            identifier: notificationIdentifier(for: item.id, kind: .dailyReminder),
            hour: TallyMath.clamp(item.dailyReminderHour, min: 0, max: 23),
            minute: TallyMath.clamp(item.dailyReminderMinute, min: 0, max: 59),
            title: displayTitle,
            body: "Don't forget to check in today to keep your \(displayTitle) streak going!"
        )
    }

    /// Computes up to `maxDays` smart upcoming streak reminders, automatically skipping:
    /// - today once already checked in or frozen
    /// - scheduled rest days (not in `activeWeekdaysMask`)
    /// - days before `startDay` or past `endDay`
    /// - fire dates already in the past
    nonisolated static func upcomingStreakReminders(
        for item: CountdownItemValue,
        at now: Date,
        maxDays: Int = 7,
        calendar: Calendar = .current
    ) -> [ScheduledAlert] {
        guard item.mode == .streak && item.alertsEnabled, maxDays > 0 else { return [] }
        let snap = streakSnapshot(for: item, at: now, calendar: calendar)
        guard !snap.isComplete else { return [] }

        let hour = TallyMath.clamp(item.dailyReminderHour, min: 0, max: 23)
        let minute = TallyMath.clamp(item.dailyReminderMinute, min: 0, max: 59)
        let mask = WeekdayMask.normalized(item.activeWeekdaysMask)
        let completedKeys = Set(item.completedDayKeys)
        let frozenKeys = Set(item.frozenDayKeys)
        let displayTitle = item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Tally: Count"
            : item.title.trimmingCharacters(in: .whitespacesAndNewlines)

        var alerts: [ScheduledAlert] = []
        let today = calendar.startOfDay(for: now)
        let scanHorizon = max(14, maxDays * 3)

        for offset in 0..<scanHorizon {
            guard alerts.count < maxDays else { break }
            guard let candidateDay = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let normalizedDay = calendar.startOfDay(for: candidateDay)

            if normalizedDay < snap.startDay { continue }
            if let endDay = snap.endDay, normalizedDay > endDay { break }
            if !WeekdayMask.isActive(date: normalizedDay, in: mask, calendar: calendar) { continue }

            let key = dayKey(for: normalizedDay, calendar: calendar)
            if completedKeys.contains(key) || frozenKeys.contains(key) { continue }

            var comps = calendar.dateComponents([.year, .month, .day], from: normalizedDay)
            comps.hour = hour
            comps.minute = minute
            comps.second = 0
            guard let fireDate = calendar.date(from: comps), fireDate > now else { continue }

            alerts.append(
                ScheduledAlert(
                    identifier: streakReminderIdentifier(for: item.id, dayKey: key),
                    kind: .dailyReminder,
                    fireDate: fireDate,
                    title: displayTitle,
                    body: "Don't forget to check in today to keep your \(displayTitle) streak going!"
                )
            )
        }

        return alerts
    }

    nonisolated static func formatLeadTime(minutes: Int) -> String {
        let clamped = max(0, minutes)
        if clamped == 0 { return "None" }

        let days = clamped / 1440
        let remainingAfterDays = clamped % 1440
        let hours = remainingAfterDays / 60
        let mins = remainingAfterDays % 60

        var parts: [String] = []
        if days > 0 {
            parts.append(days == 1 ? "1 day" : "\(days) days")
        }
        if hours > 0 {
            parts.append(hours == 1 ? "1 hour" : "\(hours) hours")
        }
        if mins > 0 {
            parts.append(mins == 1 ? "1 minute" : "\(mins) minutes")
        }
        return parts.joined(separator: " ")
    }

    nonisolated static func formatDailyReminderTime(hour: Int, minute: Int, calendar: Calendar = .current) -> String {
        var comps = DateComponents()
        comps.hour = TallyMath.clamp(hour, min: 0, max: 23)
        comps.minute = TallyMath.clamp(minute, min: 0, max: 59)
        let date = calendar.date(from: comps) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }
}
