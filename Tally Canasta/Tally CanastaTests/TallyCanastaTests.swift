import Foundation
import SwiftData
import TallyCore
import Testing
@testable import Tally_Canasta

@Suite("CanastaScorer & Rules Tests")
struct CanastaScorerTests {
    @Test("Scores melds, canastas, going out, and in-hand penalties accurately")
    func standardRoundScoring() {
        let rules = RuleSet.makeClassicPreset().scoringRules
        let input = CanastaTeamRoundInput(
            red3s: 2,
            mixedCanastas: 1,
            pureCanastas: 1,
            wentOut: true,
            wentOutConcealed: false,
            jokers: 2,      // 100
            deuces: 3,      // 60
            aces: 4,        // 80
            highCards: 5,   // 50
            lowCards: 4,    // 20
            black3s: 2,     // 10
            jokersInHand: 1, // -50
            deucesInHand: 1  // -20
        )
        // Base: 200 (red3) + 300 (mixed) + 500 (pure) + 100 (out) = 1100
        // Cards: 100 + 60 + 80 + 50 + 20 + 10 = 320
        // Penalty: 50 + 20 = 70
        // Total: 1100 + 320 - 70 = 1350
        #expect(CanastaScorer.roundTotal(for: input, rules: rules) == 1350)
    }

    @Test("Red 3s double at 4+ for both positive and negative penalty counts")
    func red3DoublingPositiveAndNegative() {
        let rules = RuleSet.makeClassicPreset().scoringRules

        #expect(CanastaScorer.roundTotal(for: CanastaTeamRoundInput(red3s: 3), rules: rules) == 300)
        #expect(CanastaScorer.roundTotal(for: CanastaTeamRoundInput(red3s: 4), rules: rules) == 800)
        #expect(CanastaScorer.roundTotal(for: CanastaTeamRoundInput(red3s: -3), rules: rules) == -300)
        #expect(CanastaScorer.roundTotal(for: CanastaTeamRoundInput(red3s: -4), rules: rules) == -800)
    }

    @Test("Concealed going out replaces standard going out bonus rather than stacking")
    func concealedReplacesStandardOut() {
        let rules = RuleSet.makeClassicPreset().scoringRules
        let input = CanastaTeamRoundInput(wentOut: true, wentOutConcealed: true)
        #expect(CanastaScorer.roundTotal(for: input, rules: rules) == 200)
    }

    @Test("Supports custom rule bonuses above 999 points without truncation")
    func highValueCustomRules() {
        var rules = RuleSet.makeClassicPreset().scoringRules
        rules.purePts = 1500
        rules.outConcealedPts = 2000
        let input = CanastaTeamRoundInput(pureCanastas: 2, wentOutConcealed: true)
        #expect(CanastaScorer.roundTotal(for: input, rules: rules) == 5000)
    }

    @Test("Opening meld requirements match Classic and Modern American presets")
    func openingMeldThresholds() {
        let classic = RuleSet.makeClassicPreset().scoringRules
        #expect(classic.openingMeldRequirement(for: -100) == 15)
        #expect(classic.openingMeldRequirement(for: 0) == 50)
        #expect(classic.openingMeldRequirement(for: 1499) == 50)
        #expect(classic.openingMeldRequirement(for: 1500) == 90)
        #expect(classic.openingMeldRequirement(for: 3000) == 120)

        let modern = RuleSet.makeModernAmericanPreset().scoringRules
        #expect(modern.openingMeldRequirement(for: -50) == 125)
        #expect(modern.openingMeldRequirement(for: 0) == 125)
        #expect(modern.openingMeldRequirement(for: 2999) == 125)
        #expect(modern.openingMeldRequirement(for: 3000) == 155)
        #expect(modern.openingMeldRequirement(for: 5000) == 180)
    }
}

@Suite("Canasta Game & Draft Lifecycle Tests")
@MainActor
struct CanastaGameTests {
    @Test("DraftRoundData enforces cross-team mutual exclusion for going out")
    func crossTeamGoingOutMutualExclusion() {
        var draft = DraftRoundData()
        draft.setWentOut(true, concealed: false, for: .team1)
        #expect(draft.team1.wentOut)
        #expect(!draft.team2.wentOut)

        draft.setWentOut(true, concealed: true, for: .team2)
        #expect(!draft.team1.wentOut)
        #expect(!draft.team1.wentOutConcealed)
        #expect(!draft.team2.wentOut)
        #expect(draft.team2.wentOutConcealed)
    }

    @Test("Winner and tie detection work for 2-team and 3-team games")
    func winnerAndTieDetection() throws {
        let schema = Schema([CanastaGame.self, Round.self, RuleSet.self, TallyPlayer.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let rules = RuleSet.makeClassicPreset()
        rules.targetScore = 1000
        context.insert(rules)

        let game = CanastaGame(team1Name: "North", team2Name: "South", team3Name: "East", rules: rules)
        context.insert(game)

        // Round 1: North = 1000 (2 pure), South = 1000 (2 pure), East = 500 (1 pure) -> Tied at target
        let r1 = Round(roundNumber: 1)
        r1.apply(CanastaTeamRoundInput(pureCanastas: 2), for: .team1)
        r1.apply(CanastaTeamRoundInput(pureCanastas: 2), for: .team2)
        r1.apply(CanastaTeamRoundInput(pureCanastas: 1), for: .team3)
        context.insert(r1)
        game.rounds.append(r1)
        #expect(context.saveReportingError() == nil)

        #expect(game.winner == nil)
        #expect(game.isTiedAtOrAboveTarget)

        // Round 2: East scores 1000 -> East = 1500 wins
        let r2 = Round(roundNumber: 2)
        r2.apply(CanastaTeamRoundInput(pureCanastas: 2), for: .team3)
        context.insert(r2)
        game.rounds.append(r2)
        #expect(context.saveReportingError() == nil)

        #expect(game.winner == "East")
        #expect(!game.isTiedAtOrAboveTarget)

        // Delete Round 1 and verify renumbering
        game.rounds.removeAll(where: { $0.persistentModelID == r1.persistentModelID })
        context.delete(r1)
        game.renumberRounds()
        #expect(context.saveReportingError() == nil)
        #expect(game.sortedRounds.map(\.roundNumber) == [1])

        // Cascade delete removes remaining rounds
        context.delete(game)
        #expect(context.saveReportingError() == nil)
        #expect(try context.fetch(FetchDescriptor<Round>()).isEmpty)
    }

    @Test("TallyCanastaDeepLink builds and parses game, new-round, new-game, and how-to-play URLs cleanly")
    func deepLinkRoundTrip() {
        let gameID = UUID()

        #expect(TallyCanastaDeepLink.parse(TallyCanastaDeepLink.game(gameID).url) == .game(gameID))
        #expect(TallyCanastaDeepLink.parse(TallyCanastaDeepLink.newRound(gameID: gameID).url) == .newRound(gameID: gameID))
        #expect(TallyCanastaDeepLink.parse(TallyCanastaDeepLink.newGame.url) == .newGame)
        #expect(TallyCanastaDeepLink.parse(TallyCanastaDeepLink.howToPlay.url) == .howToPlay)
        #expect(TallyCanastaDeepLink.parse(URL(string: "https://example.com")!) == nil)
        #expect(TallyCanastaDeepLink.parse(URL(string: "tallycanasta://game/invalid-id")!) == nil)
    }

    @Test("Wild Canasta and Quick Points (direct card points & hand penalty) score and clamp accurately")
    func wildCanastaAndQuickPointsScoring() {
        let handAndFoot = RuleSet.makeHandAndFootPreset().scoringRules
        #expect(handAndFoot.wildCanastaPts == 1500)
        #expect(handAndFoot.targetScore == 10000)

        let input = CanastaTeamRoundInput(
            red3s: 2,                  // 200
            mixedCanastas: 1,          // 300
            pureCanastas: 1,           // 500
            wildCanastas: 1,           // 1500
            wentOut: true,             // 100
            directCardPoints: 385,     // +385
            directHandPenaltyPoints: 75 // -75
        )
        // Base: 200 + 300 + 500 + 1500 + 100 = 2600; +385 - 75 = +310 -> 2910
        #expect(CanastaScorer.roundTotal(for: input, rules: handAndFoot) == 2910)
        #expect(input.usesDirectPoints)

        // Classic preset has wildCanastaPts == 0, so wildCanastas adds 0
        let classic = RuleSet.makeClassicPreset().scoringRules
        #expect(classic.wildCanastaPts == 0)
        #expect(CanastaScorer.roundTotal(for: CanastaTeamRoundInput(wildCanastas: 2), rules: classic) == 0)
    }

    @Test("Hand & Foot and Samba presets expose expected targets, bonuses, and opening meld thresholds")
    func builtInVariantPresets() {
        let presets = RuleSet.allBuiltInPresets()
        #expect(presets.map(\.name) == ["Classic", "Modern American", "Hand & Foot", "Samba"])

        let hf = RuleSet.makeHandAndFootPreset().scoringRules
        #expect(hf.openingMeldRequirement(for: 0) == 50)
        #expect(hf.openingMeldRequirement(for: 2500) == 90)
        #expect(hf.openingMeldRequirement(for: 5000) == 120)

        let samba = RuleSet.makeSambaPreset().scoringRules
        #expect(samba.targetScore == 10000)
        #expect(samba.wildCanastaPts == 1500)
        #expect(samba.outPts == 200)
    }

    @Test("TallyCanastaTeamColor and TallyCanastaIconCatalog resolve colors, emojis, and monograms")
    func teamThemeAndIconCatalog() {
        #expect(TallyCanastaTeamColor.resolved(token: "purple", fallbackIndex: 0) == .purple)
        #expect(TallyCanastaTeamColor.resolved(token: "", fallbackIndex: 0) == .blue)
        #expect(TallyCanastaTeamColor.resolved(token: "", fallbackIndex: 1) == .red)
        #expect(TallyCanastaTeamColor.resolved(token: "", fallbackIndex: 2) == .green)

        #expect(TallyCanastaIconCatalog.isEmoji("♠️"))
        #expect(!TallyCanastaIconCatalog.isEmoji("suit.spade.fill"))
        #expect(TallyCanastaIconCatalog.extractFirstEmoji(from: "Go 🃏 Team") == "🃏")
        #expect(TallyCanastaIconCatalog.monogram(for: "North & South") == "N&")
        #expect(TallyCanastaIconCatalog.monogram(for: "Aces") == "AC")
    }

    @Test("Rotating dealer wraps cleanly for 2-team and 3-team games and hides once won")
    func dealerRotationLifecycle() {
        let rules = RuleSet.makeClassicPreset()
        rules.targetScore = 1000
        let game = CanastaGame(
            team1Name: "North",
            team2Name: "South",
            team3Name: "East",
            trackDealer: true,
            rules: rules
        )

        #expect(game.currentDealerSlot == .team1)
        game.rotateDealer()
        #expect(game.currentDealerSlot == .team2)
        game.rotateDealer()
        #expect(game.currentDealerSlot == .team3)
        game.rotateDealer()
        #expect(game.currentDealerSlot == .team1)

        game.setDealer(slot: .team3)
        #expect(game.currentDealerSlot == .team3)

        let r1 = Round(roundNumber: 1)
        r1.game = game
        r1.apply(CanastaTeamRoundInput(pureCanastas: 2), for: .team1) // 1000 -> North wins
        game.rounds = [r1]
        #expect(game.winner == "North")
        #expect(game.currentDealerSlot == nil)
    }

    @Test("CanastaStatsCalculator computes chronological win streaks, averages, best round, and Canasta totals")
    func careerStatsCalculation() {
        let rules = RuleSet.makeHandAndFootPreset()
        rules.targetScore = 1000
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        func makeGame(offset: TimeInterval, t1Pure: Int, t1Mixed: Int, t1Wild: Int, t2Pure: Int) -> CanastaGame {
            let g = CanastaGame(
                team1Name: "Aces",
                team2Name: "Kings",
                team1ColorToken: "indigo",
                team1SymbolName: "♠️",
                rules: rules
            )
            g.date = t0.addingTimeInterval(offset)
            let r = Round(roundNumber: 1)
            r.game = g
            r.apply(CanastaTeamRoundInput(mixedCanastas: t1Mixed, pureCanastas: t1Pure, wildCanastas: t1Wild), for: .team1)
            r.apply(CanastaTeamRoundInput(pureCanastas: t2Pure), for: .team2)
            g.rounds = [r]
            return g
        }

        // Chronological for Aces: Win (1500), Win (1300), Loss (500 vs 1500), Win (2000)
        let g1 = makeGame(offset: 100, t1Pure: 3, t1Mixed: 0, t1Wild: 0, t2Pure: 1) // 1500 vs 500
        let g2 = makeGame(offset: 200, t1Pure: 2, t1Mixed: 1, t1Wild: 0, t2Pure: 1) // 1300 vs 500
        let g3 = makeGame(offset: 300, t1Pure: 1, t1Mixed: 0, t1Wild: 0, t2Pure: 3) // 500 vs 1500
        let g4 = makeGame(offset: 400, t1Pure: 1, t1Mixed: 0, t1Wild: 1, t2Pure: 1) // 2000 vs 500

        // Shuffled order to verify chronological streak calculation
        let rows = CanastaStatsCalculator.compute(from: [g4, g2, g1, g3])
        let aces = try! #require(rows.first(where: { $0.teamName == "Aces" }))
        let kings = try! #require(rows.first(where: { $0.teamName == "Kings" }))

        #expect(aces.wins == 3 && aces.losses == 1)
        #expect(aces.currentWinStreak == 1)
        #expect(aces.bestWinStreak == 2)
        #expect(aces.totalPureCanastas == 7)
        #expect(aces.totalMixedCanastas == 1)
        #expect(aces.totalWildCanastas == 1)
        #expect(aces.bestRoundScore == 2000)
        #expect(aces.colorToken == "indigo")
        #expect(aces.symbolName == "♠️")

        #expect(kings.wins == 1 && kings.losses == 3)
        #expect(kings.currentWinStreak == 0)
        #expect(kings.bestWinStreak == 1)
    }

    @Test("SwiftData persists team appearance, wild canasta, quick points, dealer, and Live Activity state")
    func swiftDataPersistenceAndLiveActivityMapping() throws {
        let schema = Schema([CanastaGame.self, Round.self, RuleSet.self, TallyPlayer.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let rules = RuleSet.makeHandAndFootPreset()
        context.insert(rules)

        let game = CanastaGame(
            team1Name: "Spades",
            team2Name: "Hearts",
            team1ColorToken: "indigo",
            team2ColorToken: "orange",
            team1SymbolName: "♠️",
            team2SymbolName: "♥️",
            trackDealer: true,
            rules: rules
        )
        game.rotateDealer()

        let r1 = Round(roundNumber: 1)
        r1.apply(
            CanastaTeamRoundInput(pureCanastas: 1, wildCanastas: 1, directCardPoints: 250, directHandPenaltyPoints: 50),
            for: .team1
        )
        r1.apply(CanastaTeamRoundInput(mixedCanastas: 2, directCardPoints: 180), for: .team2)
        context.insert(game)
        context.insert(r1)
        game.rounds.append(r1)
        #expect(context.saveReportingError() == nil)

        let fetched = try #require(try context.fetch(FetchDescriptor<CanastaGame>()).first)
        #expect(fetched.ruleSetName == "Hand & Foot")
        #expect(fetched.wildCanastaPts == 1500)
        #expect(fetched.team1Total == 2200)
        #expect(fetched.team2Total == 780)
        #expect(fetched.team1SymbolName == "♠️")
        #expect(fetched.currentDealerSlot == .team2)

        #if canImport(ActivityKit)
        let state = TallyCanastaLiveActivityUpdater.makeContentState(from: fetched)
        #expect(state.teams.count == 2)
        #expect(state.teams[0].total == 2200)
        #expect(state.teams[0].symbolName == "♠️")
        #expect(state.dealerSlotRaw == CanastaTeamSlot.team2.rawValue)
        #endif
    }
}
