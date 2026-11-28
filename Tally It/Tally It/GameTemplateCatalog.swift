import SwiftUI

struct GameTemplate: Identifiable, Sendable {
    let id: String
    let name: String
    let subtitle: String
    let icon: String
    let tint: TallyItTeamColor
    let incrementsRaw: String
    let targetScore: Int?
    let maxRounds: Int?
    let lowestScoreWins: Bool
    let trackRounds: Bool
    let useCondensedView: Bool
    let trackDealer: Bool

    @MainActor
    func makeGameType() -> GameType {
        GameType(
            name: name,
            incrementsRaw: incrementsRaw,
            targetScore: targetScore,
            maxRounds: maxRounds,
            lowestScoreWins: lowestScoreWins,
            trackRounds: trackRounds,
            useCondensedView: useCondensedView
        )
    }
}

enum GameTemplateCatalog {
    static let all: [GameTemplate] = [
        GameTemplate(
            id: "cornhole",
            name: "Cornhole",
            subtitle: "First to 21 • +1, +3",
            icon: "🌽",
            tint: .orange,
            incrementsRaw: "1, 3, -1",
            targetScore: 21,
            maxRounds: nil,
            lowestScoreWins: false,
            trackRounds: true,
            useCondensedView: false,
            trackDealer: false
        ),
        GameTemplate(
            id: "pickleball",
            name: "Pickleball",
            subtitle: "First to 11 • +1, -1",
            icon: "🏓",
            tint: .green,
            incrementsRaw: "1, -1",
            targetScore: 11,
            maxRounds: nil,
            lowestScoreWins: false,
            trackRounds: false,
            useCondensedView: false,
            trackDealer: false
        ),
        GameTemplate(
            id: "hearts",
            name: "Hearts",
            subtitle: "Low wins • 100 limit",
            icon: "♥️",
            tint: .red,
            incrementsRaw: "1, 5, 13, 26",
            targetScore: 100,
            maxRounds: nil,
            lowestScoreWins: true,
            trackRounds: true,
            useCondensedView: true,
            trackDealer: true
        ),
        GameTemplate(
            id: "spades",
            name: "Spades",
            subtitle: "First to 500 • Dealer",
            icon: "♠️",
            tint: .indigo,
            incrementsRaw: "10, 50, 100, -10",
            targetScore: 500,
            maxRounds: nil,
            lowestScoreWins: false,
            trackRounds: true,
            useCondensedView: true,
            trackDealer: true
        ),
        GameTemplate(
            id: "catan",
            name: "Catan",
            subtitle: "First to 10 VP • +1, +2",
            icon: "🎲",
            tint: .orange,
            incrementsRaw: "1, 2, -1",
            targetScore: 10,
            maxRounds: nil,
            lowestScoreWins: false,
            trackRounds: false,
            useCondensedView: false,
            trackDealer: false
        ),
        GameTemplate(
            id: "golf-skyjo",
            name: "Golf / Skyjo",
            subtitle: "9 Rounds • Low wins",
            icon: "⛳",
            tint: .teal,
            incrementsRaw: "1, 5, 10, -2",
            targetScore: nil,
            maxRounds: 9,
            lowestScoreWins: true,
            trackRounds: true,
            useCondensedView: true,
            trackDealer: true
        ),
        GameTemplate(
            id: "trivia",
            name: "Trivia Night",
            subtitle: "10 Rounds • High wins",
            icon: "🧠",
            tint: .purple,
            incrementsRaw: "1, 2, 5, 10",
            targetScore: nil,
            maxRounds: 10,
            lowestScoreWins: false,
            trackRounds: true,
            useCondensedView: false,
            trackDealer: false
        ),
        GameTemplate(
            id: "phase-10",
            name: "Phase 10",
            subtitle: "10 Rounds • Low wins",
            icon: "🃏",
            tint: .blue,
            incrementsRaw: "5, 10, 15, 25",
            targetScore: nil,
            maxRounds: 10,
            lowestScoreWins: true,
            trackRounds: true,
            useCondensedView: true,
            trackDealer: true
        )
    ]
}
