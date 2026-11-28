import Foundation
import OSLog
import TallyCore
@preconcurrency import UserNotifications

protocol NotificationCenterClient: Sendable {
    func authorizationStatus() async -> UNAuthorizationStatus
    func requestAuthorization() async throws -> Bool
    func add(_ request: UNNotificationRequest) async throws
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
    func pendingNotificationIdentifiers() async -> [String]
}

struct SystemNotificationCenterClient: NotificationCenterClient {
    nonisolated func authorizationStatus() async -> UNAuthorizationStatus {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus
    }

    nonisolated func requestAuthorization() async throws -> Bool {
        try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
    }

    nonisolated func add(_ request: UNNotificationRequest) async throws {
        try await UNUserNotificationCenter.current().add(request)
    }

    nonisolated func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    nonisolated func pendingNotificationIdentifiers() async -> [String] {
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return requests.map(\.identifier)
    }
}

@MainActor
final class NotificationScheduler {
    static let shared = NotificationScheduler()

    /// Conservative cap below Apple's 64-notification per-app limit to leave headroom for transient alerts.
    static let maxSystemNotifications = 60
    static let defaultStreakLookaheadDays = 7

    private let client: any NotificationCenterClient

    init(client: any NotificationCenterClient = SystemNotificationCenterClient()) {
        self.client = client
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await client.authorizationStatus()
    }

    /// Requests notification permission if not yet determined. Returns `true` if authorized/provisional.
    @discardableResult
    func ensureAuthorization() async -> Bool {
        let status = await client.authorizationStatus()
        switch status {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            do {
                return try await client.requestAuthorization()
            } catch {
                TallyLogger.ui.error("Notification authorization request failed: \(error.localizedDescription, privacy: .public)")
                return false
            }
        @unknown default:
            return false
        }
    }

    /// Synchronous cancellation for known fixed IDs (used on immediate delete paths),
    /// plus async prefix sweep via `cancelNotificationsAsync(for:)`.
    func cancelNotifications(for itemID: UUID) {
        let identifiers = CountdownCalculator.allNotificationIdentifiers(for: itemID)
        client.removePendingNotificationRequests(withIdentifiers: identifiers)
        Task {
            await cancelNotificationsAsync(for: itemID)
        }
    }

    func cancelNotificationsAsync(for itemID: UUID) async {
        let prefix = CountdownCalculator.notificationPrefix(for: itemID)
        let pending = await client.pendingNotificationIdentifiers()
        var toRemove = Set(CountdownCalculator.allNotificationIdentifiers(for: itemID))
        for identifier in pending where identifier.hasPrefix(prefix) {
            toRemove.insert(identifier)
        }
        client.removePendingNotificationRequests(withIdentifiers: Array(toRemove))
    }

    func syncNotifications(
        for item: CountdownItem,
        now: Date = Date(),
        calendar: Calendar = .current,
        streakLookaheadDays: Int = NotificationScheduler.defaultStreakLookaheadDays
    ) async {
        await syncNotifications(
            for: item.valueSnapshot,
            now: now,
            calendar: calendar,
            streakLookaheadDays: streakLookaheadDays
        )
    }

    func syncNotifications(
        for item: CountdownItemValue,
        now: Date = Date(),
        calendar: Calendar = .current,
        streakLookaheadDays: Int = NotificationScheduler.defaultStreakLookaheadDays
    ) async {
        await cancelNotificationsAsync(for: item.id)

        let alerts: [ScheduledAlert]
        if item.mode == .streak {
            alerts = CountdownCalculator.upcomingStreakReminders(
                for: item,
                at: now,
                maxDays: max(1, streakLookaheadDays),
                calendar: calendar
            )
        } else {
            alerts = CountdownCalculator.scheduledAlerts(for: item, at: now, calendar: calendar)
        }

        guard !alerts.isEmpty else { return }

        let authorized = await ensureAuthorization()
        guard authorized else { return }

        for alert in alerts {
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            content.sound = .default

            let components = calendar.dateComponents(
                [.year, .month, .day, .hour, .minute, .second],
                from: alert.fireDate
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: alert.identifier,
                content: content,
                trigger: trigger
            )

            do {
                try await client.add(request)
            } catch {
                TallyLogger.ui.error(
                    "Failed to schedule notification \(alert.identifier, privacy: .public): \(error.localizedDescription, privacy: .public)"
                )
            }
        }
    }

    /// Synchronizes notifications across all items while respecting iOS's 64-pending-notification limit:
    /// countdown/countup alerts are scheduled first, and remaining slots are divided fairly across active streaks.
    func syncAll(
        items: [CountdownItem],
        now: Date = Date(),
        calendar: Calendar = .current
    ) async {
        await syncAllValues(items.map(\.valueSnapshot), now: now, calendar: calendar)
    }

    func syncAllValues(
        _ snapshots: [CountdownItemValue],
        now: Date = Date(),
        calendar: Calendar = .current
    ) async {
        let nonStreaks = snapshots.filter { $0.mode != .streak }
        let streaks = snapshots.filter { $0.mode == .streak }

        var usedBudget = 0
        for item in nonStreaks {
            let count = CountdownCalculator.scheduledAlerts(for: item, at: now, calendar: calendar).count
            usedBudget += count
            await syncNotifications(for: item, now: now, calendar: calendar)
        }

        let enabledStreaks = streaks.filter { $0.alertsEnabled }
        let remainingBudget = max(0, Self.maxSystemNotifications - usedBudget)
        let perStreakDays: Int
        if enabledStreaks.isEmpty {
            perStreakDays = Self.defaultStreakLookaheadDays
        } else {
            perStreakDays = max(1, min(Self.defaultStreakLookaheadDays, remainingBudget / enabledStreaks.count))
        }

        for item in streaks {
            await syncNotifications(
                for: item,
                now: now,
                calendar: calendar,
                streakLookaheadDays: perStreakDays
            )
        }
    }
}
