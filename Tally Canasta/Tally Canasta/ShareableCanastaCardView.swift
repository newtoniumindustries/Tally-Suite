import SwiftUI
import UIKit

// MARK: - 1. Shareable Canasta Game Recap Card & Sheet

struct ShareableCanastaGameCardView: View {
    let game: CanastaGame

    private var rankedSlots: [CanastaTeamSlot] {
        game.activeTeamSlots.sorted { lhs, rhs in
            let lScore = game.teamTotal(for: lhs)
            let rScore = game.teamTotal(for: rhs)
            if lScore != rScore { return lScore > rScore }
            return lhs.rawValue < rhs.rawValue
        }
    }

    private var accentColor: Color {
        guard let top = rankedSlots.first else { return .blue }
        return game.teamColor(for: top).color
    }

    private var titleLabel: String {
        let trimmed = game.ruleSetName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Canasta" : trimmed
    }

    private var statusBadge: String {
        let rCount = game.rounds.count
        let roundText = rCount == 1 ? "1 ROUND" : "\(rCount) ROUNDS"
        if game.winner != nil {
            return "FINAL • \(roundText)"
        }
        return "TARGET \(game.targetScore) • \(roundText)"
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    accentColor.opacity(0.92),
                    accentColor.opacity(0.65),
                    Color(red: 0.08, green: 0.10, blue: 0.16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(statusBadge)
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(.white.opacity(0.85))
                            .tracking(1.1)
                        Text(titleLabel)
                            .font(.title.bold())
                            .foregroundStyle(.white)
                            .lineLimit(2)
                    }

                    Spacer(minLength: 8)

                    Image(systemName: game.winner != nil ? "trophy.fill" : "suit.club.fill")
                        .font(.title2)
                        .foregroundStyle(game.winner != nil ? .yellow : .white.opacity(0.9))
                        .padding(10)
                        .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 14))
                }

                if let winner = game.winner {
                    HStack(spacing: 6) {
                        Image(systemName: "crown.fill")
                            .font(.caption)
                            .foregroundStyle(.yellow)
                        Text("\(winner) Wins!")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.18), in: Capsule())
                }

                VStack(spacing: 8) {
                    ForEach(Array(rankedSlots.enumerated()), id: \.element.id) { index, slot in
                        let name = game.teamName(for: slot)
                        let score = game.teamTotal(for: slot)
                        let pure = game.totalPureCanastas(for: slot)
                        let mixed = game.totalMixedCanastas(for: slot)
                        let wild = game.totalWildCanastas(for: slot)
                        let isWinner = game.winner == name

                        HStack(spacing: 10) {
                            Text("#\(index + 1)")
                                .font(.caption.weight(.heavy))
                                .foregroundStyle(index == 0 ? .yellow : .white.opacity(0.75))
                                .frame(width: 24, alignment: .leading)

                            TeamBadgeIcon(
                                name: name,
                                symbolName: game.teamSymbol(for: slot),
                                tint: .white,
                                size: 32,
                                cornerRadius: 8
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 4) {
                                    Text(name)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    if isWinner {
                                        Image(systemName: "crown.fill")
                                            .font(.caption2)
                                            .foregroundStyle(.yellow)
                                    }
                                }
                                let wildText = wild > 0 ? " • \(wild)W" : ""
                                Text("\(pure) Pure • \(mixed) Mixed\(wildText)")
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.76))
                            }

                            Spacer(minLength: 4)

                            Text("\(score)")
                                .font(.system(.title3, design: .rounded).weight(.heavy))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            Color.white.opacity(isWinner ? 0.24 : 0.14),
                            in: RoundedRectangle(cornerRadius: 12)
                        )
                    }
                }

                Spacer(minLength: 6)

                HStack {
                    Label("Tally: Canasta", systemImage: "suit.club.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.white.opacity(0.78))
                    Spacer()
                    Text(game.date.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.68))
                }
            }
            .padding(24)
        }
        .frame(width: 360, height: 420)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

struct ShareCanastaGameSheet: View {
    @Environment(\.dismiss) private var dismiss
    let game: CanastaGame

    @State private var renderedImage: Image?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                ShareableCanastaGameCardView(game: game)
                    .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
                    .scaleEffect(0.88)

                if let renderedImage {
                    ShareLink(
                        item: renderedImage,
                        preview: SharePreview("Tally: Canasta Recap", image: renderedImage)
                    ) {
                        Label("Share Game Recap Card", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.horizontal)
                }

                Spacer(minLength: 0)
            }
            .padding(.top, 8)
            .navigationTitle("Share Recap")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear {
                let renderer = ImageRenderer(content: ShareableCanastaGameCardView(game: game))
                renderer.scale = 3.0
                if let uiImage = renderer.uiImage {
                    renderedImage = Image(uiImage: uiImage)
                }
            }
        }
        .presentationDetents([.large])
    }
}

// MARK: - 2. Shareable Career Stats Card & Sheet

struct ShareableCanastaStatsCardView: View {
    let completedGamesCount: Int
    let rows: [CanastaCareerStatRow]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.red.opacity(0.88),
                    Color.indigo.opacity(0.78),
                    Color(red: 0.08, green: 0.10, blue: 0.16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("CAREER STATS • \(completedGamesCount) \(completedGamesCount == 1 ? "GAME" : "GAMES")")
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(.white.opacity(0.82))
                            .tracking(1.1)
                        Text("Canasta Standings")
                            .font(.title.bold())
                            .foregroundStyle(.white)
                            .lineLimit(2)
                    }

                    Spacer(minLength: 8)

                    Image(systemName: "trophy.fill")
                        .font(.title2)
                        .foregroundStyle(.yellow)
                        .padding(10)
                        .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 14))
                }

                VStack(spacing: 8) {
                    ForEach(Array(rows.prefix(5).enumerated()), id: \.element.id) { index, row in
                        let winPct = Int((row.winPercentage * 100).rounded())
                        HStack(spacing: 10) {
                            Text("#\(index + 1)")
                                .font(.caption.weight(.heavy))
                                .foregroundStyle(index == 0 ? .yellow : .white.opacity(0.75))
                                .frame(width: 24, alignment: .leading)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(row.teamName)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    if row.currentWinStreak >= 2 {
                                        Text("🔥 \(row.currentWinStreak)W")
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 1)
                                            .background(Color.orange.opacity(0.35), in: Capsule())
                                            .foregroundStyle(.white)
                                    }
                                }
                                Text("\(row.totalPureCanastas) Pure • \(row.totalMixedCanastas) Mixed • Avg \(Int(row.averageRoundScore.rounded()))/rnd")
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.76))
                            }

                            Spacer(minLength: 4)

                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(row.wins)W-\(row.losses)L")
                                    .font(.subheadline.weight(.heavy))
                                    .monospacedDigit()
                                    .foregroundStyle(.white)
                                Text("\(winPct)%")
                                    .font(.caption2.bold())
                                    .foregroundStyle(.white.opacity(0.8))
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            Color.white.opacity(index == 0 ? 0.24 : 0.14),
                            in: RoundedRectangle(cornerRadius: 12)
                        )
                    }
                }

                Spacer(minLength: 6)

                HStack {
                    Label("Tally: Canasta", systemImage: "suit.club.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.white.opacity(0.78))
                    Spacer()
                    Text(Date().formatted(date: .abbreviated, time: .omitted))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.68))
                }
            }
            .padding(24)
        }
        .frame(width: 360, height: 420)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

struct ShareCanastaStatsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let completedGamesCount: Int
    let rows: [CanastaCareerStatRow]

    @State private var renderedImage: Image?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                ShareableCanastaStatsCardView(
                    completedGamesCount: completedGamesCount,
                    rows: rows
                )
                .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
                .scaleEffect(0.88)

                if let renderedImage {
                    ShareLink(
                        item: renderedImage,
                        preview: SharePreview("Tally: Canasta Standings", image: renderedImage)
                    ) {
                        Label("Share Standings Card", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.horizontal)
                }

                Spacer(minLength: 0)
            }
            .padding(.top, 8)
            .navigationTitle("Share Stats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear {
                let card = ShareableCanastaStatsCardView(
                    completedGamesCount: completedGamesCount,
                    rows: rows
                )
                let renderer = ImageRenderer(content: card)
                renderer.scale = 3.0
                if let uiImage = renderer.uiImage {
                    renderedImage = Image(uiImage: uiImage)
                }
            }
        }
        .presentationDetents([.large])
    }
}
