import AppIntents
import SwiftUI
import WidgetKit

struct StreakControlValue: Sendable {
    let itemID: UUID?
    let title: String
    let isCompletedToday: Bool
    let currentStreak: Int
}

struct StreakControlValueProvider: AppIntentControlValueProvider {
    func previewValue(configuration: SelectStreakControlIntent) -> StreakControlValue {
        StreakControlValue(
            itemID: nil,
            title: configuration.streak?.title ?? "Daily Streak",
            isCompletedToday: false,
            currentStreak: 12
        )
    }

    func currentValue(configuration: SelectStreakControlIntent) async throws -> StreakControlValue {
        let chosenID = configuration.streak?.id
        return await MainActor.run {
            let now = Date()
            let streaks = TallyCountWidgetStore.fetchAllStreaks(now: now)
            let resolved: WidgetTimerSummary?
            if let chosenID, let exact = streaks.first(where: { $0.id == chosenID }) {
                resolved = exact
            } else {
                resolved = TallyCountWidgetStore.defaultPrimaryStreak(from: streaks, now: now)
            }

            guard let resolved else {
                return StreakControlValue(
                    itemID: nil,
                    title: "Daily Streak",
                    isCompletedToday: false,
                    currentStreak: 0
                )
            }

            let snap = CountdownCalculator.streakSnapshot(for: resolved.value, at: now)
            return StreakControlValue(
                itemID: resolved.id,
                title: resolved.title,
                isCompletedToday: snap.isCompletedToday,
                currentStreak: snap.currentStreak
            )
        }
    }
}

struct StreakCheckInControl: ControlWidget {
    static let kind = "TallyCountStreakCheckInControl"

    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(
            kind: Self.kind,
            provider: StreakControlValueProvider()
        ) { value in
            ControlWidgetToggle(
                value.title,
                isOn: value.isCompletedToday,
                action: ControlToggleStreakIntent(itemID: value.itemID ?? UUID())
            ) { isOn in
                Label(
                    isOn ? "\(value.currentStreak)d • Done" : "\(value.currentStreak)d • Check In",
                    systemImage: isOn ? "checkmark.circle.fill" : "flame.fill"
                )
            }
            .tint(.orange)
        }
        .displayName("Streak Check-In")
        .description("Toggle today's check-in for a Tally: Count daily streak right from Control Center.")
    }
}
