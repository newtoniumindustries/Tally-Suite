import SwiftData
import SwiftUI
import TallyCore
import UIKit

// MARK: - 4. The Ledger

struct GameLedgerView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var game: CanastaGame
    @Binding var autoOpenRoundForGameID: UUID?

    @State private var showingNewRoundEntry = false
    @State private var roundToEdit: Round?
    @State private var showingToolsSheet = false
    @State private var showingShareSheet = false
    @State private var showingScoreChart = true
    @State private var isLiveActivityActive = false
    @State private var celebrationTrigger = 0
    @State private var hadWinnerOnAppear = false
    @State private var saveErrorMessage: String?

    init(game: CanastaGame, autoOpenRoundForGameID: Binding<UUID?> = .constant(nil)) {
        self.game = game
        self._autoOpenRoundForGameID = autoOpenRoundForGameID
    }

    private var roundsDescending: [Round] {
        game.sortedRounds.reversed()
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    if let winner = game.winner {
                        Text("\(winner) WINS!")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color.green)
                    } else if game.isTiedAtOrAboveTarget {
                        Text("Tied at Target — Play Another Round to Break Tie")
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color.orange)
                    }

                    HStack(spacing: 0) {
                        let dealerSlot = game.currentDealerSlot
                        TeamHeaderView(
                            name: game.team1Name,
                            symbolName: game.team1SymbolName,
                            total: game.team1Total,
                            meldReq: game.openingMeld(for: game.team1Total),
                            color: game.teamColor(for: .team1).color,
                            isDealer: dealerSlot == .team1
                        )
                        Divider().frame(height: 92)
                        TeamHeaderView(
                            name: game.team2Name,
                            symbolName: game.team2SymbolName,
                            total: game.team2Total,
                            meldReq: game.openingMeld(for: game.team2Total),
                            color: game.teamColor(for: .team2).color,
                            isDealer: dealerSlot == .team2
                        )

                        if game.isThreeTeams {
                            Divider().frame(height: 92)
                            TeamHeaderView(
                                name: game.team3Name,
                                symbolName: game.team3SymbolName,
                                total: game.team3Total,
                                meldReq: game.openingMeld(for: game.team3Total),
                                color: game.teamColor(for: .team3).color,
                                isDealer: dealerSlot == .team3
                            )
                        }
                    }

                    if let dealerSlot = game.currentDealerSlot, game.winner == nil {
                        let dealerColor = game.teamColor(for: dealerSlot).color
                        Divider()
                        HStack(spacing: 8) {
                            Image(systemName: "person.crop.circle.badge.checkmark")
                                .font(.caption.bold())
                                .foregroundStyle(dealerColor)
                            Text("Dealer:")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(game.teamName(for: dealerSlot))
                                .font(.caption.bold())
                                .lineLimit(1)
                            Spacer()
                            Button {
                                rotateDealerManually()
                            } label: {
                                Label("Next", systemImage: "arrow.triangle.2.circlepath")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(dealerColor.opacity(0.16), in: Capsule())
                                    .foregroundStyle(dealerColor)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color(.secondarySystemBackground))
                    }

                    Divider()
                }

                List {
                    #if canImport(ActivityKit)
                    if game.winner == nil {
                        Section {
                            Button {
                                toggleLiveActivity()
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: isLiveActivityActive ? "stop.circle.fill" : "rectangle.inset.filled.and.person.filled")
                                        .font(.subheadline)
                                    Text(isLiveActivityActive ? "Stop Dynamic Island & Lock Screen" : "Pin to Dynamic Island & Lock Screen")
                                        .font(.caption.bold())
                                    Spacer()
                                    if isLiveActivityActive {
                                        Text("LIVE")
                                            .font(.caption2.weight(.heavy))
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(Color.green.opacity(0.2), in: Capsule())
                                            .foregroundStyle(.green)
                                    }
                                }
                                .foregroundStyle(isLiveActivityActive ? .orange : .accentColor)
                            }
                        }
                    }
                    #endif

                    if !game.rounds.isEmpty {
                        Section {
                            CanastaScoreChartView(game: game, isExpanded: $showingScoreChart)
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                        }
                    }

                    Section(roundsDescending.isEmpty ? "" : "Rounds (\(roundsDescending.count)) — Tap to Edit") {
                        if roundsDescending.isEmpty {
                            Text("No rounds recorded yet. Tap Record Round below to begin.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .listRowBackground(Color.clear)
                        } else {
                            ForEach(roundsDescending) { round in
                                Button(action: { roundToEdit = round }) {
                                    VStack(spacing: 4) {
                                        HStack {
                                            Text("R\(round.roundNumber)")
                                                .font(.caption.bold())
                                                .monospacedDigit()
                                                .foregroundStyle(.secondary)
                                                .frame(minWidth: 28, alignment: .leading)

                                            roundScoreCell(
                                                score: round.team1RoundTotal,
                                                input: round.input(for: .team1)
                                            )

                                            roundScoreCell(
                                                score: round.team2RoundTotal,
                                                input: round.input(for: .team2)
                                            )

                                            if game.isThreeTeams {
                                                roundScoreCell(
                                                    score: round.team3RoundTotal,
                                                    input: round.input(for: .team3)
                                                )
                                            }
                                        }
                                    }
                                    .padding(.vertical, 2)
                                }
                                .foregroundStyle(.primary)
                                .accessibilityLabel(roundAccessibilityLabel(round))
                            }
                            .onDelete(perform: deleteRounds)
                        }
                    }
                }

                let gameFinished = game.winner != nil
                Button(action: { showingNewRoundEntry = true }) {
                    Text(gameFinished ? "Game Complete" : "Record Round")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(gameFinished ? Color.secondary.opacity(0.35) : Color.accentColor)
                        .foregroundStyle(gameFinished ? Color.secondary : Color.white)
                        .clipShape(.rect(cornerRadius: 10))
                }
                .padding()
                .disabled(gameFinished)
            }

            CelebrationBurstView(
                trigger: celebrationTrigger,
                tintColor: winnerTintColor
            )
        }
        .navigationTitle(game.ruleSetName.isEmpty ? "Scoreboard" : game.ruleSetName)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            hadWinnerOnAppear = game.winner != nil
            refreshLiveActivityStatus()
            triggerAutoOpenRoundIfNeeded()
        }
        .onChange(of: autoOpenRoundForGameID) { _, _ in
            triggerAutoOpenRoundIfNeeded()
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    showingToolsSheet = true
                } label: {
                    Label("Table Tools", systemImage: "plus.forwardslash.minus")
                }

                Button {
                    showingShareSheet = true
                } label: {
                    Label("Share Recap", systemImage: "square.and.arrow.up")
                }

                if game.winner == nil {
                    Menu {
                        Button {
                            toggleDealerTracking()
                        } label: {
                            Label(
                                game.trackDealer ? "Hide Dealer Tracker" : "Track Rotating Dealer",
                                systemImage: game.trackDealer ? "checkmark.circle.fill" : "person.crop.circle"
                            )
                        }
                        if game.trackDealer {
                            Button {
                                rotateDealerManually()
                            } label: {
                                Label("Advance Dealer", systemImage: "arrow.triangle.2.circlepath")
                            }
                        }
                    } label: {
                        Label("Game Options", systemImage: "ellipsis.circle")
                    }
                }
            }
        }
        .sheet(isPresented: $showingNewRoundEntry) {
            RoundEntrySheet(game: game, editingRound: nil) {
                checkWinnerCelebration()
            }
        }
        .sheet(item: $roundToEdit) { round in
            RoundEntrySheet(game: game, editingRound: round) {
                checkWinnerCelebration()
            }
        }
        .sheet(isPresented: $showingToolsSheet) {
            CanastaTableToolsSheet(game: game) { slot in
                game.trackDealer = true
                game.setDealer(slot: slot)
                if let error = modelContext.saveReportingError() {
                    saveErrorMessage = error
                } else {
                    syncExtensionsAndLiveActivity()
                }
            }
        }
        .sheet(isPresented: $showingShareSheet) {
            ShareCanastaGameSheet(game: game)
        }
        .alert(
            "Could Not Save",
            isPresented: Binding(
                get: { saveErrorMessage != nil },
                set: { if !$0 { saveErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { saveErrorMessage = nil }
        } message: {
            Text(saveErrorMessage ?? "")
        }
    }

    private var winnerTintColor: Color {
        guard let winner = game.winner else { return .green }
        for slot in game.activeTeamSlots where game.teamName(for: slot) == winner {
            return game.teamColor(for: slot).color
        }
        return .green
    }

    @ViewBuilder
    private func roundScoreCell(score: Int, input: CanastaTeamRoundInput) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 3) {
                Text(formattedRoundScore(score))
                    .font(.system(.body, design: .rounded).weight(.bold))
                    .foregroundStyle(score < 0 ? .red : .primary)
                    .monospacedDigit()
                if input.wentOutConcealed {
                    Image(systemName: "star.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(.purple)
                } else if input.wentOut {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(.orange)
                }
            }

            let summary = canastaBadgeSummary(for: input)
            if !summary.isEmpty {
                Text(summary)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func canastaBadgeSummary(for input: CanastaTeamRoundInput) -> String {
        var tags: [String] = []
        if input.pureCanastas > 0 { tags.append("\(input.pureCanastas)P") }
        if input.mixedCanastas > 0 { tags.append("\(input.mixedCanastas)M") }
        if input.wildCanastas > 0 { tags.append("\(input.wildCanastas)W") }
        return tags.joined(separator: " ")
    }

    private func formattedRoundScore(_ score: Int) -> String {
        score >= 0 ? "+\(score)" : "\(score)"
    }

    private func triggerAutoOpenRoundIfNeeded() {
        guard autoOpenRoundForGameID == game.gameID else { return }
        autoOpenRoundForGameID = nil
        if game.winner == nil {
            showingNewRoundEntry = true
        }
    }

    private func checkWinnerCelebration() {
        let nowHasWinner = game.winner != nil
        if nowHasWinner && !hadWinnerOnAppear {
            hadWinnerOnAppear = true
            celebrationTrigger += 1
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } else if !nowHasWinner {
            hadWinnerOnAppear = false
        }
        refreshLiveActivityStatus()
    }

    private func toggleDealerTracking() {
        withAnimation {
            game.trackDealer.toggle()
        }
        if let error = modelContext.saveReportingError() {
            saveErrorMessage = error
            return
        }
        syncExtensionsAndLiveActivity()
    }

    private func rotateDealerManually() {
        withAnimation {
            game.rotateDealer()
        }
        if let error = modelContext.saveReportingError() {
            saveErrorMessage = error
            return
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        syncExtensionsAndLiveActivity()
    }

    private func refreshLiveActivityStatus() {
        #if canImport(ActivityKit)
        isLiveActivityActive = LiveActivityManager.shared.isActive(for: game.gameID)
        #endif
    }

    private func toggleLiveActivity() {
        #if canImport(ActivityKit)
        Task {
            if LiveActivityManager.shared.isActive(for: game.gameID) {
                await LiveActivityManager.shared.end(for: game.gameID)
            } else if let error = await LiveActivityManager.shared.start(for: game) {
                saveErrorMessage = error
            }
            refreshLiveActivityStatus()
        }
        #endif
    }

    private func syncExtensionsAndLiveActivity() {
        TallyCanastaWidgetStore.reloadControls()
        #if canImport(ActivityKit)
        Task {
            await LiveActivityManager.shared.updateIfActive(for: game)
            refreshLiveActivityStatus()
        }
        #endif
    }

    private func roundAccessibilityLabel(_ round: Round) -> String {
        var parts = [
            "Round \(round.roundNumber)",
            "\(game.team1Name) \(formattedRoundScore(round.team1RoundTotal))",
            "\(game.team2Name) \(formattedRoundScore(round.team2RoundTotal))"
        ]
        if game.isThreeTeams {
            parts.append("\(game.team3Name) \(formattedRoundScore(round.team3RoundTotal))")
        }
        parts.append("Tap to edit")
        return parts.joined(separator: ", ")
    }

    private func deleteRounds(offsets: IndexSet) {
        let snapshot = roundsDescending
        let toDelete = offsets.compactMap { snapshot.indices.contains($0) ? snapshot[$0] : nil }
        for round in toDelete {
            game.rounds.removeAll(where: { $0.persistentModelID == round.persistentModelID })
            modelContext.delete(round)
        }
        game.renumberRounds()
        if let error = modelContext.saveReportingError() {
            saveErrorMessage = error
        } else {
            hadWinnerOnAppear = game.winner != nil
            syncExtensionsAndLiveActivity()
        }
    }
}

struct TeamHeaderView: View {
    let name: String
    let symbolName: String
    let total: Int
    let meldReq: Int
    let color: Color
    let isDealer: Bool

    @ScaledMetric(relativeTo: .largeTitle) private var scoreFontSize: CGFloat = 34

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                TeamBadgeIcon(
                    name: name,
                    symbolName: symbolName,
                    tint: color,
                    size: 22,
                    cornerRadius: 6
                )
                Text(name)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if isDealer {
                    Text("D")
                        .font(.system(size: 9, weight: .heavy))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(color.opacity(0.22), in: Capsule())
                        .foregroundStyle(color)
                }
            }

            Text("\(total)")
                .font(.system(size: min(scoreFontSize, 46), weight: .heavy, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            Text("Meld req: \(meldReq)")
                .font(.caption2)
                .fontWeight(.medium)
                .monospacedDigit()
                .lineLimit(1)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(color.opacity(0.15))
                .foregroundStyle(color)
                .clipShape(.rect(cornerRadius: 6))
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 4)
        .padding(.vertical, 12)
        .background(color.opacity(0.05))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name), total \(total) points, opening meld requirement \(meldReq)\(isDealer ? ", current dealer" : "")")
    }
}
