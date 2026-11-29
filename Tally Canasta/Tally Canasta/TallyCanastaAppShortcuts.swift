import AppIntents

struct TallyCanastaAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CheckCanastaScoreIntent(),
            phrases: [
                "Check score in \(.applicationName)",
                "Canasta score in \(.applicationName)"
            ],
            shortTitle: "Check Canasta Score",
            systemImageName: "suit.club.fill"
        )
        AppShortcut(
            intent: CheckOpeningMeldIntent(),
            phrases: [
                "Opening meld in \(.applicationName)",
                "Meld requirement in \(.applicationName)"
            ],
            shortTitle: "Opening Meld",
            systemImageName: "rectangle.stack.fill"
        )
        AppShortcut(
            intent: RecordCanastaRoundShortcutIntent(),
            phrases: [
                "Record round in \(.applicationName)",
                "Add round in \(.applicationName)"
            ],
            shortTitle: "Record Round",
            systemImageName: "plus.circle.fill"
        )
    }
}
