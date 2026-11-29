import SwiftData
import SwiftUI
import TallyCore

struct CanastaStatsView: View {
    @Query(sort: \CanastaGame.date, order: .reverse) private var games: [CanastaGame]
    @State private var showingShareSheet = false

    private var completedGames: [CanastaGame] {
        games.filter { $0.winner != nil }
    }

    private var standings: [CanastaCareerStatRow] {
        CanastaStatsCalculator.compute(from: completedGames)
    }

    private var totalRoundsPlayed: Int {
        completedGames.reduce(0) { $0 + $1.rounds.count }
    }

    private var totalPureCanastas: Int {
        standings.reduce(0) { $0 + $1.totalPureCanastas }
    }

    var body: some View {
        NavigationStack {
            Group {
                if standings.isEmpty {
                    ContentUnavailableView(
                        "No Completed Games Yet",
                        systemImage: "trophy.fill",
                        description: Text("Finish a Canasta game to unlock team standings, win streaks, and lifetime Canasta totals.")
                    )
                } else {
                    List {
                        Section {
                            HStack {
                                CanastaStatSummaryBox(title: "Games", value: "\(completedGames.count)")
                                Divider()
                                CanastaStatSummaryBox(title: "Rounds", value: "\(totalRoundsPlayed)")
                                Divider()
                                CanastaStatSummaryBox(title: "Pure", value: "\(totalPureCanastas)")
                                Divider()
                                CanastaStatSummaryBox(title: "Leader", value: standings.first?.teamName ?? "-")
                            }
                            .padding(.vertical, 4)
                        }

                        Section("Career Leaderboard") {
                            ForEach(Array(standings.enumerated()), id: \.element.id) { index, row in
                                let winPct = Int((row.winPercentage * 100).rounded())
                                let tint = TallyCanastaTeamColor.resolved(token: row.colorToken, fallbackIndex: index).color

                                HStack(spacing: 10) {
                                    Text("#\(index + 1)")
                                        .font(.subheadline.weight(.heavy))
                                        .foregroundStyle(index == 0 ? Color.orange : Color.secondary)
                                        .frame(minWidth: 26, alignment: .leading)

                                    TeamBadgeIcon(
                                        name: row.teamName,
                                        symbolName: row.symbolName,
                                        tint: tint,
                                        size: 34,
                                        cornerRadius: 9
                                    )

                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(row.teamName)
                                                .font(.headline)
                                                .lineLimit(1)
                                            if row.currentWinStreak >= 2 {
                                                Text("🔥 \(row.currentWinStreak)W")
                                                    .font(.caption2.weight(.heavy))
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(Color.orange.opacity(0.16), in: Capsule())
                                                    .foregroundStyle(.orange)
                                            }
                                        }

                                        let avgRnd = Int(row.averageRoundScore.rounded())
                                        let bestRnd = row.bestRoundScore.map { " • Best Rnd \($0)" } ?? ""
                                        Text("Avg \(avgRnd)/rnd\(bestRnd)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)

                                        let wildSuffix = row.totalWildCanastas > 0 ? " • \(row.totalWildCanastas) Wild" : ""
                                        let streakSuffix = row.bestWinStreak >= 2 ? " • Best \(row.bestWinStreak)W" : ""
                                        Text("\(row.totalPureCanastas) Pure • \(row.totalMixedCanastas) Mixed\(wildSuffix)\(streakSuffix)")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }

                                    Spacer(minLength: 4)

                                    VStack(alignment: .trailing, spacing: 3) {
                                        Text("\(row.wins)W - \(row.losses)L")
                                            .font(.subheadline.bold())
                                            .monospacedDigit()
                                        Text("\(winPct)% Win")
                                            .font(.caption.bold())
                                            .foregroundStyle(row.winPercentage >= 0.5 ? Color.green : Color.secondary)
                                    }
                                }
                                .padding(.vertical, 3)
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Stats")
            .toolbar {
                if !standings.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            showingShareSheet = true
                        } label: {
                            Label("Share Stats", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .sheet(isPresented: $showingShareSheet) {
                ShareCanastaStatsSheet(
                    completedGamesCount: completedGames.count,
                    rows: standings
                )
            }
        }
    }
}

private struct CanastaStatSummaryBox: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            Text(value)
                .font(.subheadline.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
