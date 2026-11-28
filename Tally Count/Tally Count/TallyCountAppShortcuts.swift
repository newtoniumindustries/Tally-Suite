import AppIntents

struct TallyCountAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CheckInStreakShortcutIntent(),
            phrases: [
                "Check in on \(\.$streak) in \(.applicationName)",
                "Log \(\.$streak) in \(.applicationName)",
                "Check in on my streak in \(.applicationName)"
            ],
            shortTitle: "Check In Streak",
            systemImageName: "flame.fill"
        )
    }
}
