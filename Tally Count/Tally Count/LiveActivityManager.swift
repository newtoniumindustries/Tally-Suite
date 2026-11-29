#if canImport(ActivityKit)
import ActivityKit
import Foundation
import OSLog
import TallyCore

@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()

    private init() {}

    var areActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    func isActive(for timerID: UUID) -> Bool {
        Activity<TallyCountActivityAttributes>.activities.contains {
            $0.attributes.timerID == timerID
        }
    }

    /// Starts (or replaces) a Live Activity on the Lock Screen & Dynamic Island for a Countdown or Count Up.
    /// Returns an optional user-facing error message if starting fails.
    @discardableResult
    func start(for item: CountdownItem, now: Date = Date()) async -> String? {
        guard item.mode != .streak else { return nil }
        guard areActivitiesEnabled else {
            return "Live Activities are turned off for Tally: Count in iOS Settings."
        }

        // End any existing activity for this timer to avoid duplicates
        await end(for: item.id)

        let snap = item.snapshot(at: now)
        let attributes = TallyCountActivityAttributes(
            timerID: item.id,
            title: item.title,
            symbolName: item.symbolName,
            colorToken: item.colorTheme.rawValue,
            modeRaw: item.mode.rawValue,
            isAllDay: item.isAllDay
        )
        let state = TallyCountActivityAttributes.ContentState(
            startDate: snap.effectiveStartDate,
            targetDate: snap.effectiveTargetDate ?? snap.effectiveStartDate,
            hasTargetDate: snap.hasGoal,
            isComplete: snap.isComplete,
            displayUnitRaw: item.displayUnitStyle.rawValue
        )

        let staleDate: Date? = (item.mode == .countdown || item.hasTargetDate)
            ? snap.effectiveTargetDate?.addingTimeInterval(3600)
            : nil
        let content = ActivityContent(state: state, staleDate: staleDate)

        do {
            _ = try Activity.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            return nil
        } catch {
            TallyLogger.ui.error("Failed to start Live Activity: \(error.localizedDescription, privacy: .public)")
            return "Could not start Live Activity (\(error.localizedDescription))."
        }
    }

    func updateIfActive(for item: CountdownItem, now: Date = Date()) async {
        let existing = Activity<TallyCountActivityAttributes>.activities.filter {
            $0.attributes.timerID == item.id
        }
        guard !existing.isEmpty else { return }

        if item.mode == .streak {
            await end(for: item.id)
            return
        }

        // If fixed attributes (title, icon, color, mode) changed, seamlessly recreate the activity
        let needsRestart = existing.contains {
            $0.attributes.title != item.title
                || $0.attributes.symbolName != item.symbolName
                || $0.attributes.colorToken != item.colorTheme.rawValue
                || $0.attributes.modeRaw != item.mode.rawValue
                || $0.attributes.isAllDay != item.isAllDay
        }
        if needsRestart {
            _ = await start(for: item, now: now)
            return
        }

        let snap = item.snapshot(at: now)
        let state = TallyCountActivityAttributes.ContentState(
            startDate: snap.effectiveStartDate,
            targetDate: snap.effectiveTargetDate ?? snap.effectiveStartDate,
            hasTargetDate: snap.hasGoal,
            isComplete: snap.isComplete,
            displayUnitRaw: item.displayUnitStyle.rawValue
        )
        let staleDate: Date? = (item.mode == .countdown || item.hasTargetDate)
            ? snap.effectiveTargetDate?.addingTimeInterval(3600)
            : nil
        let content = ActivityContent(state: state, staleDate: staleDate)
        await Self.updateActivities(for: item.id, content: content)
    }

    func end(for timerID: UUID) async {
        await Self.endActivities(for: timerID)
    }

    nonisolated private static func updateActivities(
        for timerID: UUID,
        content: ActivityContent<TallyCountActivityAttributes.ContentState>
    ) async {
        for activity in Activity<TallyCountActivityAttributes>.activities where activity.attributes.timerID == timerID {
            await activity.update(content)
        }
    }

    nonisolated private static func endActivities(for timerID: UUID) async {
        for activity in Activity<TallyCountActivityAttributes>.activities where activity.attributes.timerID == timerID {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    /// Reconciles active Live Activities against persisted items on launch / foreground:
    /// ends orphaned activities and updates live state for existing timers.
    func reconcile(with items: [CountdownItem], now: Date = Date()) async {
        let itemsByID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let activeIDs = Set(Activity<TallyCountActivityAttributes>.activities.map(\.attributes.timerID))
        for timerID in activeIDs {
            if let item = itemsByID[timerID] {
                await updateIfActive(for: item, now: now)
            } else {
                await end(for: timerID)
            }
        }
    }
}
#endif
