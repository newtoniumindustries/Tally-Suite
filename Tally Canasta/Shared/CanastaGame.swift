import Foundation
import SwiftData
import TallyCore

// MARK: - Pure Canasta Scoring Domain Types

nonisolated enum CanastaTeamSlot: Int, CaseIterable, Identifiable, Sendable {
    case team1 = 0
    case team2 = 1
    case team3 = 2

    var id: Int { rawValue }
}

nonisolated struct CanastaScoringRules: Sendable, Equatable {
    var targetScore: Int = 5000
    var red3Pts: Int = 100
    var mixedPts: Int = 300
    var purePts: Int = 500
    var wildCanastaPts: Int = 0
    var outPts: Int = 100
    var outConcealedPts: Int = 200

    var jokerPts: Int = 50
    var deucePts: Int = 20
    var acePts: Int = 20
    var highCardPts: Int = 10
    var lowCardPts: Int = 5
    var black3Pts: Int = 5

    // Configurable opening meld thresholds (defaults match Classic Canasta)
    var meldBelowZero: Int = 15
    var meldTier1Threshold: Int = 1500
    var meldTier1Requirement: Int = 50
    var meldTier2Threshold: Int = 3000
    var meldTier2Requirement: Int = 90
    var meldTier3Requirement: Int = 120

    func openingMeldRequirement(for score: Int) -> Int {
        if score < 0 { return meldBelowZero }
        if score < meldTier1Threshold { return meldTier1Requirement }
        if score < meldTier2Threshold { return meldTier2Requirement }
        return meldTier3Requirement
    }
}

nonisolated struct CanastaTeamRoundInput: Sendable, Equatable {
    var red3s: Int = 0
    var mixedCanastas: Int = 0
    var pureCanastas: Int = 0
    var wildCanastas: Int = 0
    var wentOut: Bool = false
    var wentOutConcealed: Bool = false

    var jokers: Int = 0
    var deuces: Int = 0
    var aces: Int = 0
    var highCards: Int = 0
    var lowCards: Int = 0
    var black3s: Int = 0

    var jokersInHand: Int = 0
    var deucesInHand: Int = 0
    var acesInHand: Int = 0
    var highCardsInHand: Int = 0
    var lowCardsInHand: Int = 0
    var black3sInHand: Int = 0

    /// Optional fast-entry lump-sum card points (used in Quick Points mode).
    var directCardPoints: Int = 0
    /// Optional fast-entry lump-sum in-hand penalty points (positive magnitude subtracted).
    var directHandPenaltyPoints: Int = 0

    var usesDirectPoints: Bool {
        directCardPoints != 0 || directHandPenaltyPoints != 0
    }
}

nonisolated enum CanastaScorer: Sendable {
    static let minRed3Count = -12
    static let maxRed3Count = 12

    static func roundTotal(
        for input: CanastaTeamRoundInput,
        rules: CanastaScoringRules
    ) -> Int {
        // 4 (or more) Red 3s score double (e.g. 4 * 100 * 2 = 800; -4 * 100 * 2 = -800 if penalized)
        let red3Base = TallyMath.multiply(input.red3s, rules.red3Pts)
        let red3Score = abs(input.red3s) >= 4 ? TallyMath.multiply(red3Base, 2) : red3Base

        // Concealed going out replaces the standard going-out bonus rather than stacking
        let goingOutBonus = input.wentOutConcealed
            ? rules.outConcealedPts
            : (input.wentOut ? rules.outPts : 0)

        let base = TallyMath.sum([
            red3Score,
            TallyMath.multiply(input.mixedCanastas, rules.mixedPts),
            TallyMath.multiply(input.pureCanastas, rules.purePts),
            TallyMath.multiply(input.wildCanastas, rules.wildCanastaPts),
            goingOutBonus
        ])

        let cards = TallyMath.sum([
            TallyMath.multiply(input.jokers, rules.jokerPts),
            TallyMath.multiply(input.deuces, rules.deucePts),
            TallyMath.multiply(input.aces, rules.acePts),
            TallyMath.multiply(input.highCards, rules.highCardPts),
            TallyMath.multiply(input.lowCards, rules.lowCardPts),
            TallyMath.multiply(input.black3s, rules.black3Pts),
            TallyMath.clamp(input.directCardPoints)
        ])

        let penalty = TallyMath.sum([
            TallyMath.multiply(input.jokersInHand, rules.jokerPts),
            TallyMath.multiply(input.deucesInHand, rules.deucePts),
            TallyMath.multiply(input.acesInHand, rules.acePts),
            TallyMath.multiply(input.highCardsInHand, rules.highCardPts),
            TallyMath.multiply(input.lowCardsInHand, rules.lowCardPts),
            TallyMath.multiply(input.black3sInHand, rules.black3Pts),
            TallyMath.clamp(max(0, input.directHandPenaltyPoints))
        ])

        let gross = TallyMath.add(base, cards)
        return TallyMath.subtract(gross, penalty)
    }
}

// MARK: - Reusable Scoring Templates

@Model
final class RuleSet {
    var name: String = ""
    var targetScore: Int = 5000
    var red3Pts: Int = 100
    var mixedPts: Int = 300
    var purePts: Int = 500
    var wildCanastaPts: Int = 0
    var outPts: Int = 100
    var outConcealedPts: Int = 200

    var jokerPts: Int = 50
    var deucePts: Int = 20
    var acePts: Int = 20
    var highCardPts: Int = 10
    var lowCardPts: Int = 5
    var black3Pts: Int = 5

    // Opening meld thresholds (Classic defaults for lightweight migration)
    var meldBelowZero: Int = 15
    var meldTier1Threshold: Int = 1500
    var meldTier1Requirement: Int = 50
    var meldTier2Threshold: Int = 3000
    var meldTier2Requirement: Int = 90
    var meldTier3Requirement: Int = 120

    var isBuiltIn: Bool = false

    init(
        name: String,
        targetScore: Int,
        red3Pts: Int = 100,
        mixedPts: Int = 300,
        purePts: Int = 500,
        wildCanastaPts: Int = 0,
        outPts: Int = 100,
        outConcealedPts: Int = 200,
        jokerPts: Int = 50,
        deucePts: Int = 20,
        acePts: Int = 20,
        highCardPts: Int = 10,
        lowCardPts: Int = 5,
        black3Pts: Int = 5,
        meldBelowZero: Int = 15,
        meldTier1Threshold: Int = 1500,
        meldTier1Requirement: Int = 50,
        meldTier2Threshold: Int = 3000,
        meldTier2Requirement: Int = 90,
        meldTier3Requirement: Int = 120,
        isBuiltIn: Bool = false
    ) {
        self.name = name
        self.targetScore = targetScore
        self.red3Pts = red3Pts
        self.mixedPts = mixedPts
        self.purePts = purePts
        self.wildCanastaPts = wildCanastaPts
        self.outPts = outPts
        self.outConcealedPts = outConcealedPts
        self.jokerPts = jokerPts
        self.deucePts = deucePts
        self.acePts = acePts
        self.highCardPts = highCardPts
        self.lowCardPts = lowCardPts
        self.black3Pts = black3Pts
        self.meldBelowZero = meldBelowZero
        self.meldTier1Threshold = meldTier1Threshold
        self.meldTier1Requirement = meldTier1Requirement
        self.meldTier2Threshold = meldTier2Threshold
        self.meldTier2Requirement = meldTier2Requirement
        self.meldTier3Requirement = meldTier3Requirement
        self.isBuiltIn = isBuiltIn
    }

    var scoringRules: CanastaScoringRules {
        CanastaScoringRules(
            targetScore: targetScore,
            red3Pts: red3Pts,
            mixedPts: mixedPts,
            purePts: purePts,
            wildCanastaPts: wildCanastaPts,
            outPts: outPts,
            outConcealedPts: outConcealedPts,
            jokerPts: jokerPts,
            deucePts: deucePts,
            acePts: acePts,
            highCardPts: highCardPts,
            lowCardPts: lowCardPts,
            black3Pts: black3Pts,
            meldBelowZero: meldBelowZero,
            meldTier1Threshold: meldTier1Threshold,
            meldTier1Requirement: meldTier1Requirement,
            meldTier2Threshold: meldTier2Threshold,
            meldTier2Requirement: meldTier2Requirement,
            meldTier3Requirement: meldTier3Requirement
        )
    }

    static func makeClassicPreset() -> RuleSet {
        RuleSet(
            name: "Classic",
            targetScore: 5000,
            red3Pts: 100,
            mixedPts: 300,
            purePts: 500,
            wildCanastaPts: 0,
            outPts: 100,
            outConcealedPts: 200,
            jokerPts: 50,
            deucePts: 20,
            acePts: 20,
            highCardPts: 10,
            lowCardPts: 5,
            black3Pts: 5,
            meldBelowZero: 15,
            meldTier1Threshold: 1500,
            meldTier1Requirement: 50,
            meldTier2Threshold: 3000,
            meldTier2Requirement: 90,
            meldTier3Requirement: 120,
            isBuiltIn: true
        )
    }

    static func makeModernAmericanPreset() -> RuleSet {
        RuleSet(
            name: "Modern American",
            targetScore: 8500,
            red3Pts: 100,
            mixedPts: 300,
            purePts: 500,
            wildCanastaPts: 0,
            outPts: 100,
            outConcealedPts: 200,
            jokerPts: 50,
            deucePts: 20,
            acePts: 20,
            highCardPts: 10,
            lowCardPts: 5,
            black3Pts: 5,
            meldBelowZero: 125,
            meldTier1Threshold: 3000,
            meldTier1Requirement: 125,
            meldTier2Threshold: 5000,
            meldTier2Requirement: 155,
            meldTier3Requirement: 180,
            isBuiltIn: true
        )
    }

    static func makeHandAndFootPreset() -> RuleSet {
        RuleSet(
            name: "Hand & Foot",
            targetScore: 10000,
            red3Pts: 100,
            mixedPts: 300,
            purePts: 500,
            wildCanastaPts: 1500,
            outPts: 100,
            outConcealedPts: 200,
            jokerPts: 50,
            deucePts: 20,
            acePts: 20,
            highCardPts: 10,
            lowCardPts: 5,
            black3Pts: 5,
            meldBelowZero: 50,
            meldTier1Threshold: 2500,
            meldTier1Requirement: 50,
            meldTier2Threshold: 5000,
            meldTier2Requirement: 90,
            meldTier3Requirement: 120,
            isBuiltIn: true
        )
    }

    static func makeSambaPreset() -> RuleSet {
        RuleSet(
            name: "Samba",
            targetScore: 10000,
            red3Pts: 100,
            mixedPts: 300,
            purePts: 500,
            wildCanastaPts: 1500,
            outPts: 200,
            outConcealedPts: 200,
            jokerPts: 50,
            deucePts: 20,
            acePts: 20,
            highCardPts: 10,
            lowCardPts: 5,
            black3Pts: 5,
            meldBelowZero: 15,
            meldTier1Threshold: 1500,
            meldTier1Requirement: 50,
            meldTier2Threshold: 3000,
            meldTier2Requirement: 90,
            meldTier3Requirement: 120,
            isBuiltIn: true
        )
    }

    static func allBuiltInPresets() -> [RuleSet] {
        [
            makeClassicPreset(),
            makeModernAmericanPreset(),
            makeHandAndFootPreset(),
            makeSambaPreset()
        ]
    }
}

// MARK: - Game Model

@Model
final class CanastaGame {
    var gameID: UUID = UUID()
    var team1Name: String = "Team 1"
    var team2Name: String = "Team 2"
    var team3Name: String = ""
    var team1ColorToken: String = ""
    var team2ColorToken: String = ""
    var team3ColorToken: String = ""
    var team1SymbolName: String = ""
    var team2SymbolName: String = ""
    var team3SymbolName: String = ""
    var ruleSetName: String = ""
    var trackDealer: Bool = false
    var dealerIndex: Int = 0
    var date: Date = Date()

    var targetScore: Int = 5000
    var red3Pts: Int = 100
    var mixedPts: Int = 300
    var purePts: Int = 500
    var wildCanastaPts: Int = 0
    var outPts: Int = 100
    var outConcealedPts: Int = 200
    var jokerPts: Int = 50
    var deucePts: Int = 20
    var acePts: Int = 20
    var highCardPts: Int = 10
    var lowCardPts: Int = 5
    var black3Pts: Int = 5

    var meldBelowZero: Int = 15
    var meldTier1Threshold: Int = 1500
    var meldTier1Requirement: Int = 50
    var meldTier2Threshold: Int = 3000
    var meldTier2Requirement: Int = 90
    var meldTier3Requirement: Int = 120

    @Relationship(deleteRule: .cascade, inverse: \Round.game)
    var rounds: [Round] = []

    init(
        team1Name: String = "Team 1",
        team2Name: String = "Team 2",
        team3Name: String = "",
        team1ColorToken: String = "",
        team2ColorToken: String = "",
        team3ColorToken: String = "",
        team1SymbolName: String = "",
        team2SymbolName: String = "",
        team3SymbolName: String = "",
        trackDealer: Bool = false,
        rules: RuleSet
    ) {
        self.gameID = UUID()
        self.team1Name = team1Name
        self.team2Name = team2Name
        self.team3Name = team3Name
        self.team1ColorToken = team1ColorToken
        self.team2ColorToken = team2ColorToken
        self.team3ColorToken = team3ColorToken
        self.team1SymbolName = team1SymbolName
        self.team2SymbolName = team2SymbolName
        self.team3SymbolName = team3SymbolName
        self.ruleSetName = rules.name
        self.trackDealer = trackDealer
        self.dealerIndex = 0
        self.date = Date()

        self.targetScore = rules.targetScore
        self.red3Pts = rules.red3Pts
        self.mixedPts = rules.mixedPts
        self.purePts = rules.purePts
        self.wildCanastaPts = rules.wildCanastaPts
        self.outPts = rules.outPts
        self.outConcealedPts = rules.outConcealedPts
        self.jokerPts = rules.jokerPts
        self.deucePts = rules.deucePts
        self.acePts = rules.acePts
        self.highCardPts = rules.highCardPts
        self.lowCardPts = rules.lowCardPts
        self.black3Pts = rules.black3Pts

        self.meldBelowZero = rules.meldBelowZero
        self.meldTier1Threshold = rules.meldTier1Threshold
        self.meldTier1Requirement = rules.meldTier1Requirement
        self.meldTier2Threshold = rules.meldTier2Threshold
        self.meldTier2Requirement = rules.meldTier2Requirement
        self.meldTier3Requirement = rules.meldTier3Requirement
    }

    var scoringRules: CanastaScoringRules {
        CanastaScoringRules(
            targetScore: targetScore,
            red3Pts: red3Pts,
            mixedPts: mixedPts,
            purePts: purePts,
            wildCanastaPts: wildCanastaPts,
            outPts: outPts,
            outConcealedPts: outConcealedPts,
            jokerPts: jokerPts,
            deucePts: deucePts,
            acePts: acePts,
            highCardPts: highCardPts,
            lowCardPts: lowCardPts,
            black3Pts: black3Pts,
            meldBelowZero: meldBelowZero,
            meldTier1Threshold: meldTier1Threshold,
            meldTier1Requirement: meldTier1Requirement,
            meldTier2Threshold: meldTier2Threshold,
            meldTier2Requirement: meldTier2Requirement,
            meldTier3Requirement: meldTier3Requirement
        )
    }

    var activeTeamSlots: [CanastaTeamSlot] {
        isThreeTeams ? [.team1, .team2, .team3] : [.team1, .team2]
    }

    func teamName(for slot: CanastaTeamSlot) -> String {
        switch slot {
        case .team1: return team1Name
        case .team2: return team2Name
        case .team3: return team3Name
        }
    }

    func teamColorToken(for slot: CanastaTeamSlot) -> String {
        switch slot {
        case .team1: return team1ColorToken
        case .team2: return team2ColorToken
        case .team3: return team3ColorToken
        }
    }

    func teamColor(for slot: CanastaTeamSlot) -> TallyCanastaTeamColor {
        TallyCanastaTeamColor.resolved(token: teamColorToken(for: slot), fallbackIndex: slot.rawValue)
    }

    func teamSymbol(for slot: CanastaTeamSlot) -> String {
        switch slot {
        case .team1: return team1SymbolName
        case .team2: return team2SymbolName
        case .team3: return team3SymbolName
        }
    }

    func teamTotal(for slot: CanastaTeamSlot) -> Int {
        switch slot {
        case .team1: return team1Total
        case .team2: return team2Total
        case .team3: return team3Total
        }
    }

    var currentDealerSlot: CanastaTeamSlot? {
        guard trackDealer, winner == nil else { return nil }
        let slots = activeTeamSlots
        guard !slots.isEmpty else { return nil }
        let safeIdx = ((dealerIndex % slots.count) + slots.count) % slots.count
        return slots[safeIdx]
    }

    var currentDealerName: String? {
        guard let slot = currentDealerSlot else { return nil }
        return teamName(for: slot)
    }

    func rotateDealer() {
        let count = activeTeamSlots.count
        guard count > 0 else { return }
        dealerIndex = (dealerIndex + 1) % count
    }

    func setDealer(slot: CanastaTeamSlot) {
        let slots = activeTeamSlots
        if let idx = slots.firstIndex(of: slot) {
            dealerIndex = idx
        }
    }

    func totalPureCanastas(for slot: CanastaTeamSlot) -> Int {
        rounds.reduce(0) { $0 + $1.input(for: slot).pureCanastas }
    }

    func totalMixedCanastas(for slot: CanastaTeamSlot) -> Int {
        rounds.reduce(0) { $0 + $1.input(for: slot).mixedCanastas }
    }

    func totalWildCanastas(for slot: CanastaTeamSlot) -> Int {
        rounds.reduce(0) { $0 + $1.input(for: slot).wildCanastas }
    }

    func openingMeld(for score: Int) -> Int {
        scoringRules.openingMeldRequirement(for: score)
    }

    var isThreeTeams: Bool {
        !team3Name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var sortedRounds: [Round] {
        rounds.sorted { $0.roundNumber < $1.roundNumber }
    }

    var team1Total: Int {
        rounds.reduce(0) { TallyMath.add($0, $1.team1RoundTotal) }
    }

    var team2Total: Int {
        rounds.reduce(0) { TallyMath.add($0, $1.team2RoundTotal) }
    }

    var team3Total: Int {
        rounds.reduce(0) { TallyMath.add($0, $1.team3RoundTotal) }
    }

    private var activeTeamScores: [(name: String, score: Int)] {
        if isThreeTeams {
            return [(team1Name, team1Total), (team2Name, team2Total), (team3Name, team3Total)]
        }
        return [(team1Name, team1Total), (team2Name, team2Total)]
    }

    var winner: String? {
        guard targetScore > 0 else { return nil }
        let scores = activeTeamScores
        guard let highest = scores.map(\.score).max(), highest >= targetScore else { return nil }
        let leaders = scores.filter { $0.score == highest }
        return leaders.count == 1 ? leaders[0].name : nil
    }

    var isTiedAtOrAboveTarget: Bool {
        guard targetScore > 0 else { return false }
        let scores = activeTeamScores
        guard let highest = scores.map(\.score).max(), highest >= targetScore else { return false }
        return scores.filter { $0.score == highest }.count > 1
    }

    func renumberRounds() {
        for (index, round) in sortedRounds.enumerated() {
            round.roundNumber = index + 1
        }
    }
}

// MARK: - Round Model

@Model
final class Round {
    var roundNumber: Int = 1
    var game: CanastaGame? = nil

    var t1WentOutConcealed: Bool = false
    var t2WentOutConcealed: Bool = false
    var t3WentOutConcealed: Bool = false

    var t1Red3s: Int = 0
    var t1MixedCanastas: Int = 0
    var t1PureCanastas: Int = 0
    var t1WildCanastas: Int = 0
    var t1WentOut: Bool = false

    var t2Red3s: Int = 0
    var t2MixedCanastas: Int = 0
    var t2PureCanastas: Int = 0
    var t2WildCanastas: Int = 0
    var t2WentOut: Bool = false

    var t3Red3s: Int = 0
    var t3MixedCanastas: Int = 0
    var t3PureCanastas: Int = 0
    var t3WildCanastas: Int = 0
    var t3WentOut: Bool = false

    var t1Jokers: Int = 0
    var t1Deuces: Int = 0
    var t1Aces: Int = 0
    var t1HighCards: Int = 0
    var t1LowCards: Int = 0
    var t1Black3s: Int = 0

    var t2Jokers: Int = 0
    var t2Deuces: Int = 0
    var t2Aces: Int = 0
    var t2HighCards: Int = 0
    var t2LowCards: Int = 0
    var t2Black3s: Int = 0

    var t3Jokers: Int = 0
    var t3Deuces: Int = 0
    var t3Aces: Int = 0
    var t3HighCards: Int = 0
    var t3LowCards: Int = 0
    var t3Black3s: Int = 0

    // Cards remaining in hand (subtracted as penalties)
    var t1JokersInHand: Int = 0
    var t1DeucesInHand: Int = 0
    var t1AcesInHand: Int = 0
    var t1HighCardsInHand: Int = 0
    var t1LowCardsInHand: Int = 0
    var t1Black3sInHand: Int = 0

    var t2JokersInHand: Int = 0
    var t2DeucesInHand: Int = 0
    var t2AcesInHand: Int = 0
    var t2HighCardsInHand: Int = 0
    var t2LowCardsInHand: Int = 0
    var t2Black3sInHand: Int = 0

    var t3JokersInHand: Int = 0
    var t3DeucesInHand: Int = 0
    var t3AcesInHand: Int = 0
    var t3HighCardsInHand: Int = 0
    var t3LowCardsInHand: Int = 0
    var t3Black3sInHand: Int = 0

    // Optional Quick Points lump-sum card & hand penalty points
    var t1DirectCardPts: Int = 0
    var t1DirectHandPenaltyPts: Int = 0
    var t2DirectCardPts: Int = 0
    var t2DirectHandPenaltyPts: Int = 0
    var t3DirectCardPts: Int = 0
    var t3DirectHandPenaltyPts: Int = 0

    init(roundNumber: Int) {
        self.roundNumber = roundNumber
    }

    func input(for slot: CanastaTeamSlot) -> CanastaTeamRoundInput {
        switch slot {
        case .team1:
            return CanastaTeamRoundInput(
                red3s: t1Red3s,
                mixedCanastas: t1MixedCanastas,
                pureCanastas: t1PureCanastas,
                wildCanastas: t1WildCanastas,
                wentOut: t1WentOutConcealed ? false : t1WentOut,
                wentOutConcealed: t1WentOutConcealed,
                jokers: t1Jokers,
                deuces: t1Deuces,
                aces: t1Aces,
                highCards: t1HighCards,
                lowCards: t1LowCards,
                black3s: t1Black3s,
                jokersInHand: t1JokersInHand,
                deucesInHand: t1DeucesInHand,
                acesInHand: t1AcesInHand,
                highCardsInHand: t1HighCardsInHand,
                lowCardsInHand: t1LowCardsInHand,
                black3sInHand: t1Black3sInHand,
                directCardPoints: t1DirectCardPts,
                directHandPenaltyPoints: t1DirectHandPenaltyPts
            )
        case .team2:
            return CanastaTeamRoundInput(
                red3s: t2Red3s,
                mixedCanastas: t2MixedCanastas,
                pureCanastas: t2PureCanastas,
                wildCanastas: t2WildCanastas,
                wentOut: t2WentOutConcealed ? false : t2WentOut,
                wentOutConcealed: t2WentOutConcealed,
                jokers: t2Jokers,
                deuces: t2Deuces,
                aces: t2Aces,
                highCards: t2HighCards,
                lowCards: t2LowCards,
                black3s: t2Black3s,
                jokersInHand: t2JokersInHand,
                deucesInHand: t2DeucesInHand,
                acesInHand: t2AcesInHand,
                highCardsInHand: t2HighCardsInHand,
                lowCardsInHand: t2LowCardsInHand,
                black3sInHand: t2Black3sInHand,
                directCardPoints: t2DirectCardPts,
                directHandPenaltyPoints: t2DirectHandPenaltyPts
            )
        case .team3:
            return CanastaTeamRoundInput(
                red3s: t3Red3s,
                mixedCanastas: t3MixedCanastas,
                pureCanastas: t3PureCanastas,
                wildCanastas: t3WildCanastas,
                wentOut: t3WentOutConcealed ? false : t3WentOut,
                wentOutConcealed: t3WentOutConcealed,
                jokers: t3Jokers,
                deuces: t3Deuces,
                aces: t3Aces,
                highCards: t3HighCards,
                lowCards: t3LowCards,
                black3s: t3Black3s,
                jokersInHand: t3JokersInHand,
                deucesInHand: t3DeucesInHand,
                acesInHand: t3AcesInHand,
                highCardsInHand: t3HighCardsInHand,
                lowCardsInHand: t3LowCardsInHand,
                black3sInHand: t3Black3sInHand,
                directCardPoints: t3DirectCardPts,
                directHandPenaltyPoints: t3DirectHandPenaltyPts
            )
        }
    }

    func apply(_ input: CanastaTeamRoundInput, for slot: CanastaTeamSlot) {
        let normalizedWentOut = input.wentOutConcealed ? false : input.wentOut
        switch slot {
        case .team1:
            t1Red3s = input.red3s
            t1MixedCanastas = input.mixedCanastas
            t1PureCanastas = input.pureCanastas
            t1WildCanastas = input.wildCanastas
            t1WentOutConcealed = input.wentOutConcealed
            t1WentOut = normalizedWentOut
            t1Jokers = input.jokers
            t1Deuces = input.deuces
            t1Aces = input.aces
            t1HighCards = input.highCards
            t1LowCards = input.lowCards
            t1Black3s = input.black3s
            t1JokersInHand = input.jokersInHand
            t1DeucesInHand = input.deucesInHand
            t1AcesInHand = input.acesInHand
            t1HighCardsInHand = input.highCardsInHand
            t1LowCardsInHand = input.lowCardsInHand
            t1Black3sInHand = input.black3sInHand
            t1DirectCardPts = input.directCardPoints
            t1DirectHandPenaltyPts = input.directHandPenaltyPoints
        case .team2:
            t2Red3s = input.red3s
            t2MixedCanastas = input.mixedCanastas
            t2PureCanastas = input.pureCanastas
            t2WildCanastas = input.wildCanastas
            t2WentOutConcealed = input.wentOutConcealed
            t2WentOut = normalizedWentOut
            t2Jokers = input.jokers
            t2Deuces = input.deuces
            t2Aces = input.aces
            t2HighCards = input.highCards
            t2LowCards = input.lowCards
            t2Black3s = input.black3s
            t2JokersInHand = input.jokersInHand
            t2DeucesInHand = input.deucesInHand
            t2AcesInHand = input.acesInHand
            t2HighCardsInHand = input.highCardsInHand
            t2LowCardsInHand = input.lowCardsInHand
            t2Black3sInHand = input.black3sInHand
            t2DirectCardPts = input.directCardPoints
            t2DirectHandPenaltyPts = input.directHandPenaltyPoints
        case .team3:
            t3Red3s = input.red3s
            t3MixedCanastas = input.mixedCanastas
            t3PureCanastas = input.pureCanastas
            t3WildCanastas = input.wildCanastas
            t3WentOutConcealed = input.wentOutConcealed
            t3WentOut = normalizedWentOut
            t3Jokers = input.jokers
            t3Deuces = input.deuces
            t3Aces = input.aces
            t3HighCards = input.highCards
            t3LowCards = input.lowCards
            t3Black3s = input.black3s
            t3JokersInHand = input.jokersInHand
            t3DeucesInHand = input.deucesInHand
            t3AcesInHand = input.acesInHand
            t3HighCardsInHand = input.highCardsInHand
            t3LowCardsInHand = input.lowCardsInHand
            t3Black3sInHand = input.black3sInHand
            t3DirectCardPts = input.directCardPoints
            t3DirectHandPenaltyPts = input.directHandPenaltyPoints
        }
    }

    func total(for slot: CanastaTeamSlot) -> Int {
        switch slot {
        case .team1: return team1RoundTotal
        case .team2: return team2RoundTotal
        case .team3: return team3RoundTotal
        }
    }

    var wentOutSlot: CanastaTeamSlot? {
        if t1WentOut || t1WentOutConcealed { return .team1 }
        if t2WentOut || t2WentOutConcealed { return .team2 }
        if t3WentOut || t3WentOutConcealed { return .team3 }
        return nil
    }

    var wasConcealedOut: Bool {
        t1WentOutConcealed || t2WentOutConcealed || t3WentOutConcealed
    }

    var team1RoundTotal: Int {
        guard let game else { return 0 }
        return CanastaScorer.roundTotal(for: input(for: .team1), rules: game.scoringRules)
    }

    var team2RoundTotal: Int {
        guard let game else { return 0 }
        return CanastaScorer.roundTotal(for: input(for: .team2), rules: game.scoringRules)
    }

    var team3RoundTotal: Int {
        guard let game else { return 0 }
        return CanastaScorer.roundTotal(for: input(for: .team3), rules: game.scoringRules)
    }
}

// MARK: - Career Stats & Standings Calculator

nonisolated struct CanastaCareerStatRow: Identifiable, Equatable, Sendable {
    let id: String
    var teamName: String
    var colorToken: String = ""
    var symbolName: String = ""
    var wins: Int = 0
    var losses: Int = 0
    var currentWinStreak: Int = 0
    var bestWinStreak: Int = 0
    var totalPoints: Int = 0
    var totalRounds: Int = 0
    var bestRoundScore: Int? = nil
    var totalPureCanastas: Int = 0
    var totalMixedCanastas: Int = 0
    var totalWildCanastas: Int = 0

    var gamesPlayed: Int { wins + losses }

    var winPercentage: Double {
        gamesPlayed > 0 ? Double(wins) / Double(gamesPlayed) : 0.0
    }

    var averageRoundScore: Double {
        totalRounds > 0 ? Double(totalPoints) / Double(totalRounds) : 0.0
    }

    var totalCanastas: Int {
        totalPureCanastas + totalMixedCanastas + totalWildCanastas
    }
}

enum CanastaStatsCalculator {
    static func compute(from games: [CanastaGame]) -> [CanastaCareerStatRow] {
        var byKey: [String: CanastaCareerStatRow] = [:]

        // Process chronologically so currentWinStreak and bestWinStreak reflect true match history order
        let chronologicalCompleted = games
            .filter { $0.winner != nil }
            .sorted { lhs, rhs in
                if lhs.date != rhs.date { return lhs.date < rhs.date }
                return lhs.gameID.uuidString < rhs.gameID.uuidString
            }

        for game in chronologicalCompleted {
            guard let winnerName = game.winner else { continue }
            let winnerKey = winnerName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

            for slot in game.activeTeamSlots {
                let displayName = game.teamName(for: slot).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !displayName.isEmpty else { continue }
                let key = displayName.lowercased()

                var row = byKey[key] ?? CanastaCareerStatRow(id: key, teamName: displayName)
                row.teamName = displayName
                let token = game.teamColorToken(for: slot)
                if !token.isEmpty { row.colorToken = token }
                let sym = game.teamSymbol(for: slot)
                if !sym.isEmpty { row.symbolName = sym }

                let score = game.teamTotal(for: slot)
                row.totalPoints = TallyMath.add(row.totalPoints, score)
                row.totalRounds += game.rounds.count
                row.totalPureCanastas += game.totalPureCanastas(for: slot)
                row.totalMixedCanastas += game.totalMixedCanastas(for: slot)
                row.totalWildCanastas += game.totalWildCanastas(for: slot)

                for round in game.rounds {
                    let roundScore = round.total(for: slot)
                    if let currentBest = row.bestRoundScore {
                        row.bestRoundScore = max(currentBest, roundScore)
                    } else {
                        row.bestRoundScore = roundScore
                    }
                }

                if key == winnerKey {
                    row.wins += 1
                    row.currentWinStreak += 1
                    row.bestWinStreak = max(row.bestWinStreak, row.currentWinStreak)
                } else {
                    row.losses += 1
                    row.currentWinStreak = 0
                }
                byKey[key] = row
            }
        }

        return byKey.values.sorted { lhs, rhs in
            if lhs.wins != rhs.wins { return lhs.wins > rhs.wins }
            if lhs.winPercentage != rhs.winPercentage { return lhs.winPercentage > rhs.winPercentage }
            if lhs.totalPoints != rhs.totalPoints { return lhs.totalPoints > rhs.totalPoints }
            let order = lhs.teamName.localizedCaseInsensitiveCompare(rhs.teamName)
            if order != .orderedSame { return order == .orderedAscending }
            return lhs.id < rhs.id
        }
    }
}
