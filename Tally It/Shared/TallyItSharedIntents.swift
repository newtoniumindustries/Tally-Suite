import AppIntents
import Foundation
import SwiftData
import TallyCore
import WidgetKit

// MARK: - Shared Store Helper for Widgets, Controls, Live Activities & Siri Shortcuts

@MainActor
enum TallyItWidgetStore {
    private static let sharedContainer: ModelContainer? = {
        TallyItAppGroup.makeContainerResult().container
    }()

    static func makeContext() -> ModelContext? {
        guard let sharedContainer else { return nil }
        return ModelContext(sharedContainer)
    }

    static func fetchMatches() -> [Match] {
        guard let context = makeContext() else { return [] }
        let descriptor = FetchDescriptor<Match>(sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
        let all = (try? context.fetch(descriptor)) ?? []
        return all.sorted { lhs, rhs in
            if lhs.isCompleted != rhs.isCompleted { return !lhs.isCompleted }
            return lhs.startedAt > rhs.startedAt
        }
    }

    static func fetchGameTypes() -> [GameType] {
        guard let context = makeContext() else { return [] }
        let descriptor = FetchDescriptor<GameType>(sortBy: [SortDescriptor(\.name)])
        return (try? context.fetch(descriptor)) ?? []
    }

    static func resolveMatch(id: UUID?) -> Match? {
        let matches = fetchMatches()
        if let id, let exact = matches.first(where: { $0.id == id }) {
            return exact
        }
        return matches.first(where: { !$0.isCompleted }) ?? matches.first
    }

    #if canImport(ActivityKit)
    typealias LiveStateResult = TallyItActivityAttributes.ContentState
    #else
    typealias LiveStateResult = Void
    #endif

    static func adjustScore(matchID: UUID, entryID: UUID, delta: Int) -> (teamName: String, newScore: Int, gameName: String, liveState: LiveStateResult?)? {
        guard let context = makeContext() else { return nil }
        let descriptor = FetchDescriptor<Match>(predicate: #Predicate { $0.id == matchID })
        guard let match = try? context.fetch(descriptor).first,
              !match.isCompleted,
              let entry = match.entries.first(where: { $0.id == entryID }) else {
            return nil
        }
        entry.applyDelta(delta, trackRounds: match.trackRounds)
        _ = context.saveReportingError()
        reloadControls()
        #if canImport(ActivityKit)
        let state = TallyItLiveActivityUpdater.makeContentState(from: match)
        return (entry.teamName, entry.score, match.gameTypeName, state)
        #else
        return (entry.teamName, entry.score, match.gameTypeName, nil)
        #endif
    }

    static func advanceRound(matchID: UUID) -> (gameName: String, currentRound: Int, isCompleted: Bool, liveState: LiveStateResult?)? {
        guard let context = makeContext() else { return nil }
        let descriptor = FetchDescriptor<Match>(predicate: #Predicate { $0.id == matchID })
        guard let match = try? context.fetch(descriptor).first,
              !match.isCompleted,
              match.trackRounds else {
            return nil
        }
        let completed = match.advanceRound()
        _ = context.saveReportingError()
        reloadControls()
        #if canImport(ActivityKit)
        let state = TallyItLiveActivityUpdater.makeContentState(from: match)
        return (match.gameTypeName, match.currentRound, completed, state)
        #else
        return (match.gameTypeName, match.currentRound, completed, nil)
        #endif
    }

    static func reloadControls() {
        #if canImport(WidgetKit)
        ControlCenter.shared.reloadAllControls()
        #endif
    }
}

// MARK: - Shared Entities

struct MatchWidgetEntity: AppEntity, Identifiable, Sendable {
    let id: UUID
    let gameTypeName: String
    let scoreSummary: String
    let isCompleted: Bool

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Match")
    static let defaultQuery = MatchWidgetEntityQuery()

    nonisolated init(id: UUID, gameTypeName: String, scoreSummary: String, isCompleted: Bool) {
        self.id = id
        self.gameTypeName = gameTypeName
        self.scoreSummary = scoreSummary
        self.isCompleted = isCompleted
    }

    var displayRepresentation: DisplayRepresentation {
        let status = isCompleted ? "Completed" : "Live"
        return DisplayRepresentation(
            title: "\(gameTypeName)",
            subtitle: "\(status) • \(scoreSummary)"
        )
    }
}

struct MatchWidgetEntityQuery: EntityQuery, Sendable {
    nonisolated init() {}

    nonisolated func entities(for identifiers: [UUID]) async throws -> [MatchWidgetEntity] {
        let idSet = Set(identifiers)
        return await MainActor.run {
            TallyItWidgetStore.fetchMatches()
                .filter { idSet.contains($0.id) }
                .map(Self.entity(from:))
        }
    }

    nonisolated func suggestedEntities() async throws -> [MatchWidgetEntity] {
        await MainActor.run {
            TallyItWidgetStore.fetchMatches()
                .prefix(20)
                .map(Self.entity(from:))
        }
    }

    nonisolated func defaultResult() async -> MatchWidgetEntity? {
        nil
    }

    @MainActor
    private static func entity(from match: Match) -> MatchWidgetEntity {
        let summary = match.sortedEntries.map { "\($0.teamName): \($0.score)" }.joined(separator: " | ")
        return MatchWidgetEntity(
            id: match.id,
            gameTypeName: match.gameTypeName,
            scoreSummary: summary,
            isCompleted: match.isCompleted
        )
    }
}

struct GameTypeWidgetEntity: AppEntity, Identifiable, Sendable {
    let id: UUID
    let name: String

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Game Type")
    static let defaultQuery = GameTypeWidgetEntityQuery()

    nonisolated init(id: UUID, name: String) {
        self.id = id
        self.name = name
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

struct GameTypeWidgetEntityQuery: EntityQuery, Sendable {
    nonisolated init() {}

    nonisolated func entities(for identifiers: [UUID]) async throws -> [GameTypeWidgetEntity] {
        let idSet = Set(identifiers)
        return await MainActor.run {
            Self.allGameTypes().filter { idSet.contains($0.id) }
        }
    }

    nonisolated func suggestedEntities() async throws -> [GameTypeWidgetEntity] {
        await MainActor.run {
            Self.allGameTypes()
        }
    }

    nonisolated func defaultResult() async -> GameTypeWidgetEntity? {
        nil
    }

    @MainActor
    private static func allGameTypes() -> [GameTypeWidgetEntity] {
        var byID: [UUID: GameTypeWidgetEntity] = [:]
        for game in TallyItWidgetStore.fetchGameTypes() {
            byID[game.id] = GameTypeWidgetEntity(id: game.id, name: game.name)
        }
        for match in TallyItWidgetStore.fetchMatches() where match.isCompleted && byID[match.gameTypeID] == nil {
            byID[match.gameTypeID] = GameTypeWidgetEntity(id: match.gameTypeID, name: match.gameTypeName)
        }
        return byID.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

// MARK: - Interactive Score & Round AppIntents

struct AdjustTeamScoreIntent: AppIntent, Sendable {
    static let title: LocalizedStringResource = "Adjust Team Score"
    static let description = IntentDescription("Adds or subtracts points for a team in a live match.")

    @Parameter(title: "Match ID")
    var matchID: String

    @Parameter(title: "Entry ID")
    var entryID: String

    @Parameter(title: "Points")
    var delta: Int

    nonisolated init() {
        self.matchID = ""
        self.entryID = ""
        self.delta = 1
    }

    nonisolated init(matchID: UUID, entryID: UUID, delta: Int) {
        self.matchID = matchID.uuidString
        self.entryID = entryID.uuidString
        self.delta = delta
    }

    nonisolated func perform() async throws -> some IntentResult {
        guard let mID = UUID(uuidString: matchID),
              let eID = UUID(uuidString: entryID) else {
            return .result()
        }
        let result = await MainActor.run {
            TallyItWidgetStore.adjustScore(matchID: mID, entryID: eID, delta: delta)
        }
        #if canImport(ActivityKit)
        if let state = result?.liveState {
            await TallyItLiveActivityUpdater.updateIfActive(for: mID, state: state)
        }
        #endif
        return .result()
    }
}

struct AdvanceRoundIntent: AppIntent, Sendable {
    static let title: LocalizedStringResource = "Advance to Next Round"
    static let description = IntentDescription("Commits current round scores and advances the match to the next round.")

    @Parameter(title: "Match ID")
    var matchID: String

    nonisolated init() {
        self.matchID = ""
    }

    nonisolated init(matchID: UUID) {
        self.matchID = matchID.uuidString
    }

    nonisolated func perform() async throws -> some IntentResult {
        guard let mID = UUID(uuidString: matchID) else { return .result() }
        let result = await MainActor.run {
            TallyItWidgetStore.advanceRound(matchID: mID)
        }
        #if canImport(ActivityKit)
        if let state = result?.liveState {
            await TallyItLiveActivityUpdater.updateIfActive(for: mID, state: state)
        }
        #endif
        return .result()
    }
}

// MARK: - Siri & Shortcuts AppIntents

struct AdvanceRoundShortcutIntent: AppIntent, Sendable {
    static let title: LocalizedStringResource = "Next Round"
    static let description = IntentDescription("Advances your active Tally: It match to the next round.")

    @Parameter(title: "Match")
    var match: MatchWidgetEntity?

    nonisolated init() {}

    nonisolated init(match: MatchWidgetEntity? = nil) {
        self.match = match
    }

    nonisolated func perform() async throws -> some IntentResult & ProvidesDialog {
        let resolvedID: UUID?
        if let chosen = match?.id {
            resolvedID = chosen
        } else {
            resolvedID = await MainActor.run {
                TallyItWidgetStore.fetchMatches().first(where: { !$0.isCompleted && $0.trackRounds })?.id
            }
        }

        guard let targetID = resolvedID else {
            return .result(dialog: "You don't have an active round-based match in Tally: It right now.")
        }

        let outcome = await MainActor.run {
            TallyItWidgetStore.advanceRound(matchID: targetID)
        }
        guard let outcome else {
            return .result(dialog: "That match could not be advanced.")
        }

        #if canImport(ActivityKit)
        if let state = outcome.liveState {
            await TallyItLiveActivityUpdater.updateIfActive(for: targetID, state: state)
        }
        #endif

        if outcome.isCompleted {
            return .result(dialog: "Finished \(outcome.gameName)! Final results are recorded in Standings.")
        }
        return .result(dialog: "Advanced \(outcome.gameName) to Round \(outcome.currentRound).")
    }
}

struct ScorePointsShortcutIntent: AppIntent, Sendable {
    static let title: LocalizedStringResource = "Score Points"
    static let description = IntentDescription("Adds or subtracts points for a team in your active Tally: It match.")

    @Parameter(title: "Team Name")
    var teamName: String

    @Parameter(title: "Points", default: 1)
    var points: Int

    @Parameter(title: "Match")
    var match: MatchWidgetEntity?

    nonisolated init() {
        self.teamName = ""
        self.points = 1
    }

    nonisolated func perform() async throws -> some IntentResult & ProvidesDialog {
        let query = teamName.trimmingCharacters(in: .whitespacesAndNewlines)
        let matchIDParam = match?.id
        let lookup = await MainActor.run { () -> (matchID: UUID, entryID: UUID)? in
            guard let activeMatch = TallyItWidgetStore.resolveMatch(id: matchIDParam),
                  !activeMatch.isCompleted else {
                return nil
            }
            let sorted = activeMatch.sortedEntries
            let entry: MatchScoreEntry?
            if query.isEmpty {
                entry = sorted.first
            } else {
                entry = sorted.first(where: { $0.teamName.localizedCaseInsensitiveCompare(query) == .orderedSame })
                    ?? sorted.first(where: { $0.teamName.localizedCaseInsensitiveContains(query) })
            }
            guard let matched = entry else { return nil }
            return (activeMatch.id, matched.id)
        }

        guard let lookup else {
            return .result(dialog: "Couldn't find an active team matching \"\(query)\" in Tally: It.")
        }

        let outcome = await MainActor.run {
            TallyItWidgetStore.adjustScore(matchID: lookup.matchID, entryID: lookup.entryID, delta: points)
        }
        guard let outcome else {
            return .result(dialog: "Couldn't update that score right now.")
        }

        #if canImport(ActivityKit)
        if let state = outcome.liveState {
            await TallyItLiveActivityUpdater.updateIfActive(for: lookup.matchID, state: state)
        }
        #endif

        let sign = points >= 0 ? "+\(points)" : "\(points)"
        return .result(dialog: "Added \(sign) to \(outcome.teamName). They now have \(outcome.newScore) points in \(outcome.gameName).")
    }
}
