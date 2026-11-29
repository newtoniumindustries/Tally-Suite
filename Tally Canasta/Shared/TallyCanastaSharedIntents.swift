import AppIntents
import Foundation
import SwiftData
import TallyCore
import WidgetKit

// MARK: - Shared Store Helper for Widgets, Controls, Live Activities & Siri Shortcuts

@MainActor
enum TallyCanastaWidgetStore {
    private static let sharedContainer: ModelContainer? = {
        TallyCanastaAppGroup.makeContainerResult().container
    }()

    static func makeContext() -> ModelContext? {
        guard let sharedContainer else { return nil }
        return ModelContext(sharedContainer)
    }

    static func fetchGames() -> [CanastaGame] {
        guard let context = makeContext() else { return [] }
        let descriptor = FetchDescriptor<CanastaGame>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        let all = (try? context.fetch(descriptor)) ?? []
        return all.sorted { lhs, rhs in
            let lhsActive = lhs.winner == nil
            let rhsActive = rhs.winner == nil
            if lhsActive != rhsActive { return lhsActive }
            return lhs.date > rhs.date
        }
    }

    static func resolveGame(id: UUID?) -> CanastaGame? {
        let games = fetchGames()
        if let id, let exact = games.first(where: { $0.gameID == id }) {
            return exact
        }
        return games.first(where: { $0.winner == nil }) ?? games.first
    }

    static func reloadControls() {
        #if canImport(WidgetKit)
        ControlCenter.shared.reloadAllControls()
        #endif
    }
}

// MARK: - Extension-Safe Pending Launch Handoff (Control Center / Siri -> Record Round)

nonisolated enum TallyCanastaLaunchHandoff {
    private static let pendingRecordGameIDKey = "tallyCanastaPendingRecordGameID"

    static func setPendingRecordRound(gameID: UUID?) {
        let defaults = UserDefaults(suiteName: TallyCanastaAppGroup.identifier)
        if let gameID {
            defaults?.set(gameID.uuidString, forKey: pendingRecordGameIDKey)
        } else {
            defaults?.set("ACTIVE", forKey: pendingRecordGameIDKey)
        }
    }

    /// Consumes and clears any pending Control Center / Siri request to open Record Round.
    /// Returns `(hasPending: Bool, gameID: UUID?)`.
    static func consumePendingRecordRound() -> (hasPending: Bool, gameID: UUID?) {
        let defaults = UserDefaults(suiteName: TallyCanastaAppGroup.identifier)
        guard let raw = defaults?.string(forKey: pendingRecordGameIDKey) else {
            return (false, nil)
        }
        defaults?.removeObject(forKey: pendingRecordGameIDKey)
        return (true, UUID(uuidString: raw))
    }
}

// MARK: - Shared Entities

struct CanastaGameWidgetEntity: AppEntity, Identifiable, Sendable {
    let id: UUID
    let matchupTitle: String
    let scoreSummary: String
    let isComplete: Bool

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Canasta Game")
    static let defaultQuery = CanastaGameWidgetEntityQuery()

    nonisolated init(id: UUID, matchupTitle: String, scoreSummary: String, isComplete: Bool) {
        self.id = id
        self.matchupTitle = matchupTitle
        self.scoreSummary = scoreSummary
        self.isComplete = isComplete
    }

    var displayRepresentation: DisplayRepresentation {
        let status = isComplete ? "Complete" : "In Progress"
        return DisplayRepresentation(
            title: "\(matchupTitle)",
            subtitle: "\(status) • \(scoreSummary)"
        )
    }
}

struct CanastaGameWidgetEntityQuery: EntityQuery, Sendable {
    nonisolated init() {}

    nonisolated func entities(for identifiers: [UUID]) async throws -> [CanastaGameWidgetEntity] {
        let idSet = Set(identifiers)
        return await MainActor.run {
            TallyCanastaWidgetStore.fetchGames()
                .filter { idSet.contains($0.gameID) }
                .map(Self.entity(from:))
        }
    }

    nonisolated func suggestedEntities() async throws -> [CanastaGameWidgetEntity] {
        await MainActor.run {
            TallyCanastaWidgetStore.fetchGames()
                .prefix(20)
                .map(Self.entity(from:))
        }
    }

    nonisolated func defaultResult() async -> CanastaGameWidgetEntity? {
        nil
    }

    @MainActor
    private static func entity(from game: CanastaGame) -> CanastaGameWidgetEntity {
        let title = game.isThreeTeams
            ? "\(game.team1Name) vs \(game.team2Name) vs \(game.team3Name)"
            : "\(game.team1Name) vs \(game.team2Name)"
        let summary = game.isThreeTeams
            ? "\(game.team1Total) / \(game.team2Total) / \(game.team3Total)"
            : "\(game.team1Total) / \(game.team2Total)"
        return CanastaGameWidgetEntity(
            id: game.gameID,
            matchupTitle: title,
            scoreSummary: summary,
            isComplete: game.winner != nil
        )
    }
}

// MARK: - Siri & Shortcuts AppIntents

struct CheckCanastaScoreIntent: AppIntent, Sendable {
    static let title: LocalizedStringResource = "Check Canasta Score"
    static let description = IntentDescription("Reads out the live team scores and opening meld requirements for your active Canasta game.")

    @Parameter(title: "Game")
    var game: CanastaGameWidgetEntity?

    nonisolated init() {}

    nonisolated init(game: CanastaGameWidgetEntity? = nil) {
        self.game = game
    }

    nonisolated func perform() async throws -> some IntentResult & ProvidesDialog {
        let gameIDParam = game?.id
        let speech: String = await MainActor.run {
            guard let resolved = TallyCanastaWidgetStore.resolveGame(id: gameIDParam) else {
                return "You don't have a Canasta game saved in Tally: Canasta yet."
            }
            let parts = resolved.activeTeamSlots.map { slot -> String in
                let name = resolved.teamName(for: slot)
                let score = resolved.teamTotal(for: slot)
                let meld = resolved.openingMeld(for: score)
                return "\(name) has \(score) points and needs a \(meld)-point opening meld"
            }
            if let winner = resolved.winner {
                return "\(winner) won! Final scores: " + parts.joined(separator: ". ") + "."
            }
            let dealerSuffix = resolved.currentDealerName.map { " Current dealer is \($0)." } ?? ""
            return "Target \(resolved.targetScore). " + parts.joined(separator: ". ") + "." + dealerSuffix
        }
        return .result(dialog: "\(speech)")
    }
}

struct CheckOpeningMeldIntent: AppIntent, Sendable {
    static let title: LocalizedStringResource = "Check Opening Meld"
    static let description = IntentDescription("Speaks each team's required opening meld points for your active Canasta game.")

    @Parameter(title: "Game")
    var game: CanastaGameWidgetEntity?

    nonisolated init() {}

    nonisolated init(game: CanastaGameWidgetEntity? = nil) {
        self.game = game
    }

    nonisolated func perform() async throws -> some IntentResult & ProvidesDialog {
        let gameIDParam = game?.id
        let speech: String = await MainActor.run {
            guard let resolved = TallyCanastaWidgetStore.resolveGame(id: gameIDParam) else {
                return "You don't have an active Canasta game in Tally: Canasta right now."
            }
            let lines = resolved.activeTeamSlots.map { slot -> String in
                let name = resolved.teamName(for: slot)
                let score = resolved.teamTotal(for: slot)
                let meld = resolved.openingMeld(for: score)
                return "\(name) needs \(meld) points"
            }
            return "Opening meld requirements: " + lines.joined(separator: ", ") + "."
        }
        return .result(dialog: "\(speech)")
    }
}

struct RecordCanastaRoundShortcutIntent: AppIntent, Sendable {
    static let title: LocalizedStringResource = "Record Canasta Round"
    static let description = IntentDescription("Opens Tally: Canasta directly to record the next round for your active game.")
    static let openAppWhenRun: Bool = true

    @Parameter(title: "Game")
    var game: CanastaGameWidgetEntity?

    nonisolated init() {}

    nonisolated init(game: CanastaGameWidgetEntity? = nil) {
        self.game = game
    }

    nonisolated func perform() async throws -> some IntentResult {
        TallyCanastaLaunchHandoff.setPendingRecordRound(gameID: game?.id)
        return .result()
    }
}
