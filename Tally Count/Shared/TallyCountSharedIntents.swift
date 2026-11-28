import AppIntents
import Foundation
import SwiftData
import TallyCore
import WidgetKit

// MARK: - Shared Widget & Shortcut Data Store

struct WidgetTimerSummary: Sendable, Equatable, Identifiable {
    let id: UUID
    let title: String
    let symbolName: String
    let colorTheme: CountdownThemeColor
    let isPinned: Bool
    let value: CountdownItemValue

    nonisolated init(
        id: UUID,
        title: String,
        symbolName: String,
        colorTheme: CountdownThemeColor,
        isPinned: Bool,
        value: CountdownItemValue
    ) {
        self.id = id
        self.title = title
        self.symbolName = symbolName
        self.colorTheme = colorTheme
        self.isPinned = isPinned
        self.value = value
    }
}

@MainActor
enum TallyCountWidgetStore {
    private static let sharedContainer: ModelContainer? = {
        TallyCountAppGroup.makeContainerResult().container
    }()

    static func makeContext() -> ModelContext? {
        guard let sharedContainer else { return nil }
        return ModelContext(sharedContainer)
    }

    static func fetchAllTimers(now: Date = Date()) -> [WidgetTimerSummary] {
        guard let context = makeContext() else { return [] }
        let descriptor = FetchDescriptor<CountdownItem>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        guard let items = try? context.fetch(descriptor) else { return [] }

        var didAdvance = false
        for item in items {
            if item.advanceIfRepeatingPast(now) {
                didAdvance = true
            }
        }
        if didAdvance {
            context.saveLoggingErrors(reloadWidgets: false)
        }

        return items.map { item in
            WidgetTimerSummary(
                id: item.id,
                title: item.title,
                symbolName: item.symbolName,
                colorTheme: item.colorTheme,
                isPinned: item.isPinned,
                value: item.valueSnapshot
            )
        }
    }

    static func fetchAllStreaks(now: Date = Date()) -> [WidgetTimerSummary] {
        fetchAllTimers(now: now).filter { $0.value.mode == .streak }
    }

    static func defaultPrimaryTimer(from timers: [WidgetTimerSummary], now: Date = Date()) -> WidgetTimerSummary? {
        let pinned = timers.filter { $0.isPinned }
        if let firstPinned = sortBySoonest(pinned, now: now).first {
            return firstPinned
        }
        let active = timers.filter { !CountdownCalculator.snapshot(for: $0.value, at: now).isComplete }
        return sortBySoonest(active, now: now).first ?? timers.first
    }

    static func defaultPrimaryStreak(from streaks: [WidgetTimerSummary], now: Date = Date()) -> WidgetTimerSummary? {
        let pinned = streaks.filter { $0.isPinned }
        if let firstPinned = pinned.first {
            return firstPinned
        }
        let uncheckedToday = streaks.filter { !CountdownCalculator.streakSnapshot(for: $0.value, at: now).isCompletedToday }
        return uncheckedToday.first ?? streaks.first
    }

    static func sortBySoonest(_ timers: [WidgetTimerSummary], now: Date) -> [WidgetTimerSummary] {
        timers.sorted { lhs, rhs in
            let lSnap = CountdownCalculator.snapshot(for: lhs.value, at: now)
            let rSnap = CountdownCalculator.snapshot(for: rhs.value, at: now)
            let lDate = lSnap.effectiveTargetDate ?? lSnap.effectiveStartDate
            let rDate = rSnap.effectiveTargetDate ?? rSnap.effectiveStartDate
            if lDate != rDate {
                return lDate < rDate
            }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
    }

    /// Toggles a streak completion day, saves to the App Group store, reloads widgets & controls,
    /// and returns the updated item value snapshot so callers can immediately refresh smart reminders.
    @discardableResult
    static func toggleStreakDay(itemID: UUID, day: Date, now: Date = Date()) -> CountdownItemValue? {
        guard let context = makeContext() else { return nil }
        let descriptor = FetchDescriptor<CountdownItem>(
            predicate: #Predicate { $0.id == itemID }
        )
        guard let item = try? context.fetch(descriptor).first else { return nil }
        if item.toggleCompletion(on: day, now: now) {
            context.saveLoggingErrors(reloadWidgets: true)
            reloadControls()
            return item.valueSnapshot
        }
        return nil
    }

    /// Marks today complete (idempotent check-in for Siri Shortcuts) and returns `(title, currentStreak, alreadyDone, valueSnapshot)`.
    static func checkInStreakToday(itemID: UUID, now: Date = Date()) -> (title: String, streak: Int, wasAlreadyCompleted: Bool, snapshot: CountdownItemValue)? {
        guard let context = makeContext() else { return nil }
        let descriptor = FetchDescriptor<CountdownItem>(
            predicate: #Predicate { $0.id == itemID }
        )
        guard let item = try? context.fetch(descriptor).first, item.mode == .streak else { return nil }
        let alreadyDone = item.isCompleted(on: now)
        if !alreadyDone {
            _ = item.toggleCompletion(on: now, now: now)
            context.saveLoggingErrors(reloadWidgets: true)
            reloadControls()
        }
        let value = item.valueSnapshot
        let streakCount = CountdownCalculator.streakSnapshot(for: value, at: now).currentStreak
        return (title: item.title, streak: streakCount, wasAlreadyCompleted: alreadyDone, snapshot: value)
    }

    static func reloadControls() {
        #if canImport(WidgetKit)
        ControlCenter.shared.reloadAllControls()
        #endif
    }
}

// MARK: - Shared Entities

struct TimerWidgetEntity: AppEntity, Identifiable, Sendable {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Timer"
    static let defaultQuery = TimerWidgetEntityQuery()

    let id: UUID
    let title: String
    let subtitle: String

    nonisolated init(id: UUID, title: String, subtitle: String) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: "\(subtitle)"
        )
    }
}

struct TimerWidgetEntityQuery: EntityQuery, Sendable {
    nonisolated init() {}

    nonisolated func entities(for identifiers: [TimerWidgetEntity.ID]) async throws -> [TimerWidgetEntity] {
        let all = await MainActor.run { TallyCountWidgetStore.fetchAllTimers() }
        let idSet = Set(identifiers)
        return all
            .filter { idSet.contains($0.id) }
            .map { TimerWidgetEntity(id: $0.id, title: $0.title, subtitle: $0.value.mode.displayName) }
    }

    nonisolated func suggestedEntities() async throws -> [TimerWidgetEntity] {
        let all = await MainActor.run { TallyCountWidgetStore.fetchAllTimers() }
        return all.map { TimerWidgetEntity(id: $0.id, title: $0.title, subtitle: $0.value.mode.displayName) }
    }

    nonisolated func defaultResult() async -> TimerWidgetEntity? {
        let primary = await MainActor.run {
            let all = TallyCountWidgetStore.fetchAllTimers()
            return TallyCountWidgetStore.defaultPrimaryTimer(from: all)
        }
        guard let primary else { return nil }
        return TimerWidgetEntity(id: primary.id, title: primary.title, subtitle: primary.value.mode.displayName)
    }
}

struct StreakWidgetEntity: AppEntity, Identifiable, Sendable {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Daily Streak"
    static let defaultQuery = StreakWidgetEntityQuery()

    let id: UUID
    let title: String
    let symbolName: String

    nonisolated init(id: UUID, title: String, symbolName: String) {
        self.id = id
        self.title = title
        self.symbolName = symbolName
    }

    var displayRepresentation: DisplayRepresentation {
        let prefix = CountdownIconCatalog.isEmoji(symbolName) ? "\(symbolName) " : ""
        return DisplayRepresentation(title: "\(prefix)\(title)")
    }
}

struct StreakWidgetEntityQuery: EntityQuery, Sendable {
    nonisolated init() {}

    nonisolated func entities(for identifiers: [StreakWidgetEntity.ID]) async throws -> [StreakWidgetEntity] {
        let all = await MainActor.run { TallyCountWidgetStore.fetchAllStreaks() }
        let idSet = Set(identifiers)
        return all
            .filter { idSet.contains($0.id) }
            .map { StreakWidgetEntity(id: $0.id, title: $0.title, symbolName: $0.symbolName) }
    }

    nonisolated func suggestedEntities() async throws -> [StreakWidgetEntity] {
        let all = await MainActor.run { TallyCountWidgetStore.fetchAllStreaks() }
        return all.map { StreakWidgetEntity(id: $0.id, title: $0.title, symbolName: $0.symbolName) }
    }

    nonisolated func defaultResult() async -> StreakWidgetEntity? {
        let primary = await MainActor.run {
            let all = TallyCountWidgetStore.fetchAllStreaks()
            return TallyCountWidgetStore.defaultPrimaryStreak(from: all)
        }
        guard let primary else { return nil }
        return StreakWidgetEntity(id: primary.id, title: primary.title, symbolName: primary.symbolName)
    }
}

// MARK: - Interactive Check-In & Shortcut AppIntents

struct ToggleStreakTodayIntent: AppIntent, Sendable {
    static let title: LocalizedStringResource = "Check In Streak Today"
    static let description = IntentDescription("Marks or unmarks today's check-in for a daily streak.")

    @Parameter(title: "Timer ID")
    var itemID: String

    nonisolated init() {
        self.itemID = ""
    }

    nonisolated init(itemID: UUID) {
        self.itemID = itemID.uuidString
    }

    nonisolated func perform() async throws -> some IntentResult {
        guard let uuid = UUID(uuidString: itemID) else { return .result() }
        let now = Date()
        let updated = await MainActor.run {
            TallyCountWidgetStore.toggleStreakDay(itemID: uuid, day: now, now: now)
        }
        if let updated {
            await NotificationScheduler.shared.syncNotifications(for: updated, now: now)
        }
        return .result()
    }
}

struct ToggleStreakDayIntent: AppIntent, Sendable {
    static let title: LocalizedStringResource = "Toggle Streak Day"
    static let description = IntentDescription("Toggles a specific recent day's completion for a daily streak.")

    @Parameter(title: "Timer ID")
    var itemID: String

    @Parameter(title: "Day Key")
    var dayKey: String

    nonisolated init() {
        self.itemID = ""
        self.dayKey = ""
    }

    nonisolated init(itemID: UUID, dayKey: String) {
        self.itemID = itemID.uuidString
        self.dayKey = dayKey
    }

    nonisolated func perform() async throws -> some IntentResult {
        guard let uuid = UUID(uuidString: itemID),
              let day = CountdownCalculator.date(fromDayKey: dayKey) else {
            return .result()
        }
        let now = Date()
        let updated = await MainActor.run {
            TallyCountWidgetStore.toggleStreakDay(itemID: uuid, day: day, now: now)
        }
        if let updated {
            await NotificationScheduler.shared.syncNotifications(for: updated, now: now)
        }
        return .result()
    }
}

/// Interactive Control Center toggle intent backed by `SetValueIntent`.
struct ControlToggleStreakIntent: SetValueIntent, Sendable {
    static let title: LocalizedStringResource = "Toggle Daily Streak"
    static let description = IntentDescription("Checks in or undoes today's completion for a daily streak from Control Center.")

    @Parameter(title: "Streak ID")
    var itemID: String

    @Parameter(title: "Completed Today")
    var value: Bool

    nonisolated init() {
        self.itemID = ""
        self.value = false
    }

    nonisolated init(itemID: UUID) {
        self.itemID = itemID.uuidString
        self.value = false
    }

    nonisolated func perform() async throws -> some IntentResult {
        guard let uuid = UUID(uuidString: itemID) else { return .result() }
        let now = Date()
        let updated = await MainActor.run {
            TallyCountWidgetStore.toggleStreakDay(itemID: uuid, day: now, now: now)
        }
        if let updated {
            await NotificationScheduler.shared.syncNotifications(for: updated, now: now)
        }
        return .result()
    }
}

/// Siri & Shortcuts AppIntent for 1-phrase spoken or automated streak check-ins.
struct CheckInStreakShortcutIntent: AppIntent, Sendable {
    static let title: LocalizedStringResource = "Check In on Daily Streak"
    static let description = IntentDescription("Logs today's completion for one of your Tally: Count daily streaks.")

    @Parameter(title: "Streak")
    var streak: StreakWidgetEntity?

    nonisolated init() {}

    nonisolated init(streak: StreakWidgetEntity? = nil) {
        self.streak = streak
    }

    nonisolated func perform() async throws -> some IntentResult & ProvidesDialog {
        let now = Date()
        let resolvedID: UUID?
        if let chosen = streak?.id {
            resolvedID = chosen
        } else {
            resolvedID = await MainActor.run {
                let all = TallyCountWidgetStore.fetchAllStreaks(now: now)
                return TallyCountWidgetStore.defaultPrimaryStreak(from: all, now: now)?.id
            }
        }

        guard let targetID = resolvedID else {
            return .result(dialog: "You don't have any daily streaks in Tally: Count yet.")
        }

        let outcome = await MainActor.run {
            TallyCountWidgetStore.checkInStreakToday(itemID: targetID, now: now)
        }
        guard let outcome else {
            return .result(dialog: "Couldn't find that streak in Tally: Count.")
        }

        await NotificationScheduler.shared.syncNotifications(for: outcome.snapshot, now: now)

        let dayWord = outcome.streak == 1 ? "day" : "days"
        if outcome.wasAlreadyCompleted {
            return .result(dialog: "\(outcome.title) is already checked in today! Current streak: \(outcome.streak) \(dayWord).")
        }
        return .result(dialog: "Checked in on \(outcome.title)! Current streak: \(outcome.streak) \(dayWord).")
    }
}
