import Foundation
import SwiftData
import TallyCore
import Testing
@testable import Tally_It

@Suite("ScoreIncrementParser Tests")
struct ScoreIncrementParserTests {
    @Test("Parses, deduplicates, filters zeros, and falls back on invalid input")
    func parsingAndCanonicalization() {
        #expect(ScoreIncrementParser.parse("1, 5, 10, -1, 5, 0") == [1, 5, 10, -1])
        #expect(ScoreIncrementParser.parseStrict("abc, 0, ,").isEmpty)
        #expect(ScoreIncrementParser.parse("abc, 0") == ScoreIncrementParser.defaultValues)
        #expect(ScoreIncrementParser.canonicalString(from: " 3 , 1 , 3 , -1 ") == "3, 1, -1")
        #expect(ScoreIncrementParser.canonicalString(from: "invalid") == ScoreIncrementParser.defaultRaw)
    }
}

@Suite("Tally It Scoring & Match Lifecycle Tests")
@MainActor
struct TallyItMatchTests {
    private func makeEntries(scores: [Int] = [0, 0]) -> [MatchScoreEntry] {
        scores.enumerated().map { idx, score in
            MatchScoreEntry(
                teamID: UUID(),
                teamName: "Team \(idx + 1)",
                score: score,
                sortOrder: idx
            )
        }
    }

    @Test("MatchScoreEntry clamps consistently and preserves round delta invariant")
    func scoreClampingInvariant() {
        let entry = MatchScoreEntry(teamID: UUID(), teamName: "Alpha", score: TallyMath.maxMagnitude - 5)
        entry.applyDelta(20, trackRounds: true)
        #expect(entry.score == TallyMath.maxMagnitude)
        // Applied delta should only reflect +5 (the actual change before saturation)
        #expect(entry.currentRoundDelta == 5)

        entry.roundHistory = [TallyMath.maxMagnitude, TallyMath.maxMagnitude]
        entry.currentRoundDelta = 100
        entry.recalculateTotalScore()
        #expect(entry.score == TallyMath.maxMagnitude)
    }

    @Test("setScore synchronizes currentRoundDelta when tracking rounds")
    func setScoreSync() {
        let entry = MatchScoreEntry(teamID: UUID(), teamName: "Alpha", score: 10)
        entry.roundHistory = [10]
        entry.setScore(25, trackRounds: true)
        #expect(entry.score == 25)
        #expect(entry.currentRoundDelta == 15)
        entry.recalculateTotalScore()
        #expect(entry.score == 25)
    }

    @Test("Completed match without target score still highlights winner and displays banner")
    func completedMatchWinnerDisplay() {
        let gameType = GameType(name: "Freeform", targetScore: nil, maxRounds: nil, lowestScoreWins: false)
        let entries = makeEntries(scores: [40, 25])
        let match = Match(gameType: gameType, entries: entries)

        #expect(match.winningEntries.isEmpty)
        #expect(match.winnerBannerText == nil)

        match.completeMatch()
        #expect(match.isCompleted)
        #expect(match.winnerTeamID == entries[0].teamID)
        #expect(match.isHighlightedWinner(entries[0]))
        #expect(!match.isHighlightedWinner(entries[1]))
        #expect(match.winnerBannerText == "Team 1 wins!")
    }

    @Test("Completed tie highlights tied teams and reports tie banner")
    func completedTieBanner() {
        let gameType = GameType(name: "Tied Game")
        let entries = makeEntries(scores: [30, 30, 10])
        let match = Match(gameType: gameType, entries: entries)
        match.completeMatch()

        #expect(match.winnerTeamID == nil)
        #expect(match.highlightedWinners.count == 2)
        #expect(match.winnerBannerText == "Match ended in a tie: Team 1 & Team 2")
    }

    @Test("Lowest score wins highlights minimum score once any team hits target limit")
    func lowestScoreWinsLimit() {
        let gameType = GameType(name: "Hearts", targetScore: 100, lowestScoreWins: true)
        let entries = makeEntries(scores: [45, 102])
        let match = Match(gameType: gameType, entries: entries)

        #expect(match.isTargetWinner(entries[0]))
        #expect(!match.isTargetWinner(entries[1]))
    }

    @Test("Advance round, complete on maxRounds, and reopen restore exact round history without merging")
    func roundLifecycleAndReopen() {
        let gameType = GameType(name: "3-Round", maxRounds: 3, trackRounds: true)
        let entries = makeEntries()
        let match = Match(gameType: gameType, entries: entries)

        // Round 1
        entries[0].applyDelta(10, trackRounds: true)
        entries[1].applyDelta(5, trackRounds: true)
        #expect(!match.advanceRound())
        #expect(match.currentRound == 2)
        #expect(entries[0].roundHistory == [10])

        // Round 2
        entries[0].applyDelta(7, trackRounds: true)
        entries[1].applyDelta(12, trackRounds: true)
        #expect(!match.advanceRound())
        #expect(match.currentRound == 3)
        #expect(entries[0].roundHistory == [10, 7])

        // Round 3 (final)
        entries[0].applyDelta(8, trackRounds: true)
        entries[1].applyDelta(2, trackRounds: true)
        #expect(match.advanceRound())
        #expect(match.isCompleted)
        #expect(entries[0].roundHistory == [10, 7, 8])
        #expect(entries[0].score == 25)

        // Reopen restores only Round 3 delta, leaving Rounds 1 & 2 intact
        match.reopenMatch()
        #expect(!match.isCompleted)
        #expect(match.currentRound == 3)
        #expect(entries[0].roundHistory == [10, 7])
        #expect(entries[0].currentRoundDelta == 8)
        #expect(entries[0].score == 25)

        // Reset clears everything
        match.restartMatchFromZero()
        #expect(match.currentRound == 1)
        #expect(entries[0].score == 0)
        #expect(entries[0].roundHistory.isEmpty)
    }

    @Test("Standings respects lowestScoreWins tiebreaker and deterministic alphabetical ordering")
    func standingsCalculation() {
        let lowWinsGame = GameType(name: "Golf", lowestScoreWins: true)
        let teamA = UUID()
        let teamB = UUID()
        let teamC = UUID()

        // Match 1: A=10 (win), B=20 (loss)
        let m1 = Match(
            gameType: lowWinsGame,
            entries: [
                MatchScoreEntry(teamID: teamA, teamName: "Alpha", score: 10, sortOrder: 0),
                MatchScoreEntry(teamID: teamB, teamName: "Bravo", score: 20, sortOrder: 1)
            ]
        )
        m1.completeMatch()

        // Match 2: B=5 (win), A=25 (loss) -> Both have 1W-1L, B has 25 total pts vs A's 35 total pts
        let m2 = Match(
            gameType: lowWinsGame,
            entries: [
                MatchScoreEntry(teamID: teamA, teamName: "Alpha", score: 25, sortOrder: 0),
                MatchScoreEntry(teamID: teamB, teamName: "Bravo", score: 5, sortOrder: 1)
            ]
        )
        m2.completeMatch()

        let lowStandings = StandingsCalculator.compute(from: [m1, m2], preferLowerPointsOnTie: true)
        #expect(lowStandings.map(\.teamName) == ["Bravo", "Alpha"])

        let highStandings = StandingsCalculator.compute(from: [m1, m2], preferLowerPointsOnTie: false)
        #expect(highStandings.map(\.teamName) == ["Alpha", "Bravo"])

        // 3-team tie for 1st: A=10, B=10, C=50 -> A & B tie, C loses; alphabetical order A before B
        let m3 = Match(
            gameType: lowWinsGame,
            entries: [
                MatchScoreEntry(teamID: teamB, teamName: "Bravo", score: 10, sortOrder: 0),
                MatchScoreEntry(teamID: teamA, teamName: "Alpha", score: 10, sortOrder: 1),
                MatchScoreEntry(teamID: teamC, teamName: "Charlie", score: 50, sortOrder: 2)
            ]
        )
        m3.completeMatch()

        let tieStandings = StandingsCalculator.compute(from: [m3], preferLowerPointsOnTie: true)
        #expect(tieStandings.map(\.teamName) == ["Alpha", "Bravo", "Charlie"])
        #expect(tieStandings[0].ties == 1 && tieStandings[0].losses == 0)
        #expect(tieStandings[2].ties == 0 && tieStandings[2].losses == 1)
    }

    @Test("SwiftData cascade deletes MatchScoreEntry children when Match is deleted")
    func swiftDataCascadeDelete() throws {
        let schema = Schema([GameType.self, Team.self, Match.self, MatchScoreEntry.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let gameType = GameType(name: "Cornhole", targetScore: 21)
        context.insert(gameType)
        let match = Match(gameType: gameType, entries: makeEntries(scores: [12, 9]))
        context.insert(match)
        #expect(context.saveReportingError() == nil)

        #expect(try context.fetch(FetchDescriptor<MatchScoreEntry>()).count == 2)

        context.delete(match)
        #expect(context.saveReportingError() == nil)
        #expect(try context.fetch(FetchDescriptor<MatchScoreEntry>()).isEmpty)
    }

    @Test("TallyItDeepLink builds and parses match, standings, and new-match URLs cleanly")
    func deepLinkRoundTrip() {
        let matchID = UUID()
        let gameTypeID = UUID()

        #expect(TallyItDeepLink.parse(TallyItDeepLink.match(matchID).url) == .match(matchID))
        #expect(TallyItDeepLink.parse(TallyItDeepLink.standings(gameTypeID: nil).url) == .standings(gameTypeID: nil))
        #expect(TallyItDeepLink.parse(TallyItDeepLink.standings(gameTypeID: gameTypeID).url) == .standings(gameTypeID: gameTypeID))
        #expect(TallyItDeepLink.parse(TallyItDeepLink.newMatch.url) == .newMatch)
        #expect(TallyItDeepLink.parse(URL(string: "https://example.com")!) == nil)
        #expect(TallyItDeepLink.parse(URL(string: "tallyit://match/not-a-uuid")!) == nil)
    }

    @Test("TallyItTeamColor resolves stored tokens and deterministic fallbacks; TallyItIconCatalog handles emojis and monograms")
    func teamThemeAndIconCatalog() {
        #expect(TallyItTeamColor.resolved(token: "purple", fallbackIndex: 0) == .purple)
        #expect(TallyItTeamColor.resolved(token: "", fallbackIndex: 0) == .blue)
        #expect(TallyItTeamColor.resolved(token: "unknown", fallbackIndex: 1) == .red)
        #expect(TallyItTeamColor.resolved(token: "", fallbackIndex: TallyItTeamColor.allCases.count) == .blue)

        #expect(TallyItIconCatalog.isEmoji("🦁"))
        #expect(!TallyItIconCatalog.isEmoji("flame.fill"))
        #expect(!TallyItIconCatalog.isEmoji("   "))
        #expect(TallyItIconCatalog.extractFirstEmoji(from: "Go 🏀 Team!") == "🏀")
        #expect(TallyItIconCatalog.extractFirstEmoji(from: "Plain Text") == nil)
        #expect(TallyItIconCatalog.monogram(for: "Team Alpha") == "TA")
        #expect(TallyItIconCatalog.monogram(for: "Sharks") == "SH")
        #expect(TallyItIconCatalog.monogram(for: "   ") == "?")
    }

    @Test("Match rotating dealer advances automatically per round, supports manual set, and resets cleanly")
    func dealerRotationLifecycle() {
        let gameType = GameType(name: "Hearts", targetScore: 100, lowestScoreWins: true, trackRounds: true)
        let entries = makeEntries(scores: [0, 0, 0])
        let match = Match(gameType: gameType, entries: entries, trackDealer: true)

        #expect(match.currentDealerEntry?.id == entries[0].id)

        // Advancing round rotates dealer to Team 2
        match.advanceRound()
        #expect(match.currentDealerEntry?.id == entries[1].id)

        // Advancing again rotates to Team 3
        match.advanceRound()
        #expect(match.currentDealerEntry?.id == entries[2].id)

        // Advancing wraps back to Team 1
        match.advanceRound()
        #expect(match.currentDealerEntry?.id == entries[0].id)

        // Manual set
        match.setDealer(entryID: entries[2].id)
        #expect(match.currentDealerEntry?.id == entries[2].id)

        // Restart resets dealer back to index 0
        match.restartMatchFromZero()
        #expect(match.dealerIndex == 0)
        #expect(match.currentDealerEntry?.id == entries[0].id)

        // Completed match hides active dealer
        match.completeMatch()
        #expect(match.currentDealerEntry == nil)
    }

    @Test("StandingsCalculator computes chronological win streaks, best streak, average score, and best match score")
    func standingsStreaksAndAverages() {
        let gameType = GameType(name: "Cornhole", targetScore: 21)
        let teamA = UUID()
        let teamB = UUID()
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        func makeCompletedMatch(at offset: TimeInterval, scoreA: Int, scoreB: Int) -> Match {
            let m = Match(
                gameType: gameType,
                entries: [
                    MatchScoreEntry(teamID: teamA, teamName: "Alpha", score: scoreA, sortOrder: 0),
                    MatchScoreEntry(teamID: teamB, teamName: "Bravo", score: scoreB, sortOrder: 1)
                ]
            )
            m.completeMatch(at: t0.addingTimeInterval(offset))
            return m
        }

        // Chronological sequence for Alpha: Win (21), Win (22), Loss (15), Win (21)
        // Expected Alpha: 3W-1L, currentWinStreak = 1, bestWinStreak = 2, avg = 19.75, bestMatchScore = 22
        let m1 = makeCompletedMatch(at: 100, scoreA: 21, scoreB: 10)
        let m2 = makeCompletedMatch(at: 200, scoreA: 22, scoreB: 18)
        let m3 = makeCompletedMatch(at: 300, scoreA: 15, scoreB: 21)
        let m4 = makeCompletedMatch(at: 400, scoreA: 21, scoreB: 19)

        // Pass in shuffled order to verify chronological sorting
        let rows = StandingsCalculator.compute(from: [m4, m2, m1, m3], preferLowerPointsOnTie: false)
        let alpha = try! #require(rows.first(where: { $0.id == teamA }))
        let bravo = try! #require(rows.first(where: { $0.id == teamB }))

        #expect(alpha.wins == 3 && alpha.losses == 1)
        #expect(alpha.currentWinStreak == 1)
        #expect(alpha.bestWinStreak == 2)
        #expect(alpha.bestMatchScore == 22)
        #expect(abs(alpha.averageScore - 19.75) < 0.001)

        #expect(bravo.wins == 1 && bravo.losses == 3)
        #expect(bravo.currentWinStreak == 0)
        #expect(bravo.bestWinStreak == 1)
        #expect(bravo.bestMatchScore == 21)
    }

    @Test("GameTemplateCatalog provides valid presets with unique IDs and parseable increments")
    func gameTemplateCatalogValidity() {
        #expect(GameTemplateCatalog.all.count == 8)
        let ids = Set(GameTemplateCatalog.all.map(\.id))
        #expect(ids.count == GameTemplateCatalog.all.count)

        for template in GameTemplateCatalog.all {
            #expect(!template.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!ScoreIncrementParser.parseStrict(template.incrementsRaw).isEmpty)
            let gameType = template.makeGameType()
            #expect(gameType.name == template.name)
            #expect(gameType.lowestScoreWins == template.lowestScoreWins)
        }
    }

    @Test("SwiftData persists team appearance and match dealer state cleanly")
    func swiftDataTeamAppearanceAndDealerPersistence() throws {
        let schema = Schema([GameType.self, Team.self, Match.self, MatchScoreEntry.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let team = Team(name: "Sharks", colorToken: TallyItTeamColor.teal.rawValue, symbolName: "🦈")
        let game = GameType(name: "Spades", targetScore: 500)
        context.insert(team)
        context.insert(game)

        let entryA = MatchScoreEntry(
            teamID: team.id,
            teamName: team.name,
            score: 120,
            sortOrder: 0,
            colorToken: team.colorToken,
            symbolName: team.symbolName
        )
        let entryB = MatchScoreEntry(teamID: UUID(), teamName: "Eagles", score: 90, sortOrder: 1)
        let match = Match(gameType: game, entries: [entryA, entryB], trackDealer: true)
        match.rotateDealer()
        context.insert(match)
        #expect(context.saveReportingError() == nil)

        let fetchedTeams = try context.fetch(FetchDescriptor<Team>())
        #expect(fetchedTeams.first?.colorToken == "teal")
        #expect(fetchedTeams.first?.symbolName == "🦈")

        let fetchedMatches = try context.fetch(FetchDescriptor<Match>())
        let fetchedMatch = try #require(fetchedMatches.first)
        #expect(fetchedMatch.trackDealer == true)
        #expect(fetchedMatch.dealerIndex == 1)
        #expect(fetchedMatch.sortedEntries.first?.symbolName == "🦈")

        #if canImport(ActivityKit)
        let liveState = TallyItLiveActivityUpdater.makeContentState(from: fetchedMatch)
        #expect(liveState.teams.count == 2)
        #expect(liveState.teams[0].symbolName == "🦈")
        #expect(liveState.teams[0].colorToken == "teal")
        #expect(liveState.trackDealer == true)
        #expect(liveState.dealerEntryID == liveState.teams[1].entryID)
        #endif
    }
}
