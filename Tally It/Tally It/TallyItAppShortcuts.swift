import AppIntents

struct TallyItAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AdvanceRoundShortcutIntent(),
            phrases: [
                "Next round in \(.applicationName)",
                "Advance round in \(.applicationName)"
            ],
            shortTitle: "Next Round",
            systemImageName: "arrow.right.circle.fill"
        )
        AppShortcut(
            intent: ScorePointsShortcutIntent(),
            phrases: [
                "Score points in \(.applicationName)",
                "Add points in \(.applicationName)"
            ],
            shortTitle: "Score Points",
            systemImageName: "plus.circle.fill"
        )
    }
}
