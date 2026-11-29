import SwiftData
import SwiftUI
import TallyCore

enum TallyCanastaTab: Hashable {
    case games
    case stats
    case rules
}

// MARK: - 1. Root TabView & Games Dashboard

struct ContentView: View {
    @State private var selectedTab: TallyCanastaTab = .games
    @State private var pendingGameID: UUID?
    @State private var autoOpenRoundForGameID: UUID?
    @State private var pendingNewGame = false
    @State private var openHowToPlayInRules = false

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Games", systemImage: "suit.club.fill", value: TallyCanastaTab.games) {
                GamesDashboardView(
                    pendingGameID: $pendingGameID,
                    autoOpenRoundForGameID: $autoOpenRoundForGameID,
                    pendingNewGame: $pendingNewGame
                )
            }

            Tab("Stats", systemImage: "trophy.fill", value: TallyCanastaTab.stats) {
                CanastaStatsView()
            }

            Tab("Rules", systemImage: "book.pages.fill", value: TallyCanastaTab.rules) {
                CanastaRulesTabView(openHowToPlayOnAppear: $openHowToPlayInRules)
            }
        }
        .onOpenURL { url in
            handleDeepLink(url)
        }
    }

    private func handleDeepLink(_ url: URL) {
        guard let link = TallyCanastaDeepLink.parse(url) else { return }
        switch link {
        case .game(let id):
            selectedTab = .games
            autoOpenRoundForGameID = nil
            pendingGameID = id
        case .newRound(let gameID):
            selectedTab = .games
            autoOpenRoundForGameID = gameID
            pendingGameID = gameID
        case .newGame:
            selectedTab = .games
            pendingNewGame = true
        case .howToPlay:
            selectedTab = .rules
            openHowToPlayInRules = true
        }
    }
}

private struct GamesDashboardView: View {
    @Binding var pendingGameID: UUID?
    @Binding var autoOpenRoundForGameID: UUID?
    @Binding var pendingNewGame: Bool

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \CanastaGame.date, order: .reverse) private var games: [CanastaGame]
    @Query(sort: \RuleSet.name) private var ruleSets: [RuleSet]

    @State private var navigationPath: [CanastaGame] = []
    @State private var showingNewGameSheet = false
    @State private var showingRoster = false
    @State private var gamePendingDelete: CanastaGame?
    @State private var saveErrorMessage: String?
    @State private var searchText = ""
    @State private var liveActivityRefreshTick = 0

    private var trimmedSearch: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func matchesSearch(_ game: CanastaGame) -> Bool {
        guard !trimmedSearch.isEmpty else { return true }
        if game.ruleSetName.localizedCaseInsensitiveContains(trimmedSearch) { return true }
        if game.team1Name.localizedCaseInsensitiveContains(trimmedSearch) { return true }
        if game.team2Name.localizedCaseInsensitiveContains(trimmedSearch) { return true }
        if game.isThreeTeams && game.team3Name.localizedCaseInsensitiveContains(trimmedSearch) { return true }
        return false
    }

    private var activeGames: [CanastaGame] {
        games.filter { $0.winner == nil && matchesSearch($0) }
    }

    private var completedGames: [CanastaGame] {
        games.filter { $0.winner != nil && matchesSearch($0) }
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            Group {
                if games.isEmpty {
                    ContentUnavailableView(
                        "No Canasta Games Yet",
                        systemImage: "suit.club.fill",
                        description: Text("Tap + to start a new game and track rounds, melds, and canastas.")
                    )
                } else if activeGames.isEmpty && completedGames.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                } else {
                    List {
                        if !activeGames.isEmpty {
                            Section("Active Games") {
                                ForEach(activeGames) { game in
                                    NavigationLink(value: game) {
                                        GameDashboardRow(game: game)
                                    }
                                    .contextMenu {
                                        activeGameMenuItems(for: game)
                                    }
                                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                        Button(role: .destructive) {
                                            gamePendingDelete = game
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                    }
                                }
                            }
                        }

                        if !completedGames.isEmpty {
                            Section("Completed Games") {
                                ForEach(completedGames) { game in
                                    NavigationLink(value: game) {
                                        GameDashboardRow(game: game)
                                    }
                                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                        Button(role: .destructive) {
                                            gamePendingDelete = game
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search games or teams")
            .navigationTitle("Tally: Canasta")
            .navigationDestination(for: CanastaGame.self) { game in
                GameLedgerView(game: game, autoOpenRoundForGameID: $autoOpenRoundForGameID)
            }
            .onAppear {
                repairDuplicateGameIDsIfNeeded()
                _ = CanastaRuleSeeder.ensureBuiltInPresets(in: modelContext, existing: ruleSets)
                consumeLaunchHandoff()
                consumePendingNavigation()
            }
            .task {
                #if canImport(ActivityKit)
                await LiveActivityManager.shared.reconcile(with: games)
                #endif
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                consumeLaunchHandoff()
                #if canImport(ActivityKit)
                Task {
                    await LiveActivityManager.shared.reconcile(with: games)
                    liveActivityRefreshTick += 1
                }
                #endif
            }
            .onChange(of: pendingGameID) { _, _ in
                consumePendingNavigation()
            }
            .onChange(of: pendingNewGame) { _, _ in
                consumePendingNavigation()
            }
            .onChange(of: games.count) { _, _ in
                consumePendingNavigation()
            }
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Roster", systemImage: "person.3") { showingRoster = true }
                    Button("New Game", systemImage: "plus.circle.fill") { showingNewGameSheet = true }
                }
            }
            .sheet(isPresented: $showingNewGameSheet) { NewGameSheet() }
            .sheet(isPresented: $showingRoster) {
                PlayerRosterView()
                    .presentationDetents([.medium, .large])
            }
            .alert(
                "Delete Game?",
                isPresented: Binding(
                    get: { gamePendingDelete != nil },
                    set: { if !$0 { gamePendingDelete = nil } }
                ),
                presenting: gamePendingDelete
            ) { game in
                Button("Delete Game", role: .destructive) {
                    deleteGame(game)
                    gamePendingDelete = nil
                }
                Button("Cancel", role: .cancel) {
                    gamePendingDelete = nil
                }
            } message: { game in
                let matchup = game.isThreeTeams
                    ? "\(game.team1Name) vs \(game.team2Name) vs \(game.team3Name)"
                    : "\(game.team1Name) vs \(game.team2Name)"
                let roundLabel = game.rounds.count == 1 ? "1 round" : "\(game.rounds.count) rounds"
                Text("This permanently deletes \(matchup) and its \(roundLabel).")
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
    }

    @ViewBuilder
    private func activeGameMenuItems(for game: CanastaGame) -> some View {
        #if canImport(ActivityKit)
        let _ = liveActivityRefreshTick
        let isLive = LiveActivityManager.shared.isActive(for: game.gameID)
        Button {
            Task {
                if isLive {
                    await LiveActivityManager.shared.end(for: game.gameID)
                } else if let error = await LiveActivityManager.shared.start(for: game) {
                    saveErrorMessage = error
                }
                liveActivityRefreshTick += 1
            }
        } label: {
            Label(
                isLive ? "Stop Live Activity" : "Pin to Dynamic Island",
                systemImage: isLive ? "stop.circle" : "rectangle.inset.filled.and.person.filled"
            )
        }

        Divider()
        #endif

        Button(role: .destructive) {
            gamePendingDelete = game
        } label: {
            Label("Delete Game", systemImage: "trash")
        }
    }

    private func repairDuplicateGameIDsIfNeeded() {
        var seen = Set<UUID>()
        var didRepair = false
        for game in games {
            if !seen.insert(game.gameID).inserted {
                game.gameID = UUID()
                seen.insert(game.gameID)
                didRepair = true
            }
        }
        if didRepair {
            modelContext.saveLoggingErrors()
        }
    }

    private func deleteGame(_ game: CanastaGame) {
        let deletedID = game.gameID
        modelContext.delete(game)
        if let error = modelContext.saveReportingError() {
            saveErrorMessage = error
        } else {
            TallyCanastaWidgetStore.reloadControls()
            #if canImport(ActivityKit)
            Task { await LiveActivityManager.shared.end(for: deletedID) }
            #endif
        }
    }

    private func consumeLaunchHandoff() {
        let handoff = TallyCanastaLaunchHandoff.consumePendingRecordRound()
        guard handoff.hasPending else { return }
        if let requestedID = handoff.gameID,
           let matched = games.first(where: { $0.gameID == requestedID }) {
            autoOpenRoundForGameID = matched.gameID
            pendingGameID = matched.gameID
        } else if let firstActive = games.first(where: { $0.winner == nil }) {
            autoOpenRoundForGameID = firstActive.gameID
            pendingGameID = firstActive.gameID
        } else {
            showingNewGameSheet = true
        }
    }

    private func consumePendingNavigation() {
        if pendingNewGame {
            pendingNewGame = false
            showingNewGameSheet = true
        }
        guard let targetID = pendingGameID,
              let game = games.first(where: { $0.gameID == targetID }) else {
            return
        }
        pendingGameID = nil
        navigationPath = [game]
    }
}

private struct GameDashboardRow: View {
    let game: CanastaGame

    private var matchupTitle: String {
        game.isThreeTeams
            ? "\(game.team1Name) vs \(game.team2Name) vs \(game.team3Name)"
            : "\(game.team1Name) vs \(game.team2Name)"
    }

    private var scoreLine: String {
        game.isThreeTeams
            ? "\(game.team1Total) / \(game.team2Total) / \(game.team3Total)"
            : "\(game.team1Total) / \(game.team2Total)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(matchupTitle)
                    .font(.headline)
                    .lineLimit(1)
                Spacer(minLength: 6)
                Text(scoreLine)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(.primary)
            }

            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    ForEach(game.activeTeamSlots) { slot in
                        Circle()
                            .fill(game.teamColor(for: slot).color)
                            .frame(width: 7, height: 7)
                    }
                }

                if !game.ruleSetName.isEmpty {
                    Text(game.ruleSetName)
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.secondary.opacity(0.14), in: Capsule())
                }

                Text("Target \(game.targetScore)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()

                if let winner = game.winner {
                    Text("• \(winner) Won")
                        .font(.caption.bold())
                        .foregroundStyle(.green)
                        .lineLimit(1)
                } else if let dealer = game.currentDealerName {
                    Text("• D: \(dealer)")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
