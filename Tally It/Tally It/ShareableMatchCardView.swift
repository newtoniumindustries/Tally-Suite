import SwiftUI
import UIKit

// MARK: - 1. Shareable Match Recap Card & Sheet

struct ShareableMatchCardView: View {
    let match: Match

    private var rankedEntries: [MatchScoreEntry] {
        match.sortedEntries.sorted { a, b in
            if a.score != b.score {
                return match.lowestScoreWins ? (a.score < b.score) : (a.score > b.score)
            }
            return a.sortOrder < b.sortOrder
        }
    }

    private var accentColor: Color {
        rankedEntries.first?.resolvedColor.color ?? .blue
    }

    private var statusBadge: String {
        if match.isCompleted {
            return match.trackRounds ? "FINAL • \(max(1, match.completedRoundCount)) ROUNDS" : "FINAL SCORE"
        }
        if match.trackRounds {
            if let maxR = match.activeMaxRounds {
                return "ROUND \(min(match.currentRound, maxR)) OF \(maxR)"
            }
            return "ROUND \(match.currentRound)"
        }
        return "LIVE MATCH"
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
                        Text(match.gameTypeName)
                            .font(.title.bold())
                            .foregroundStyle(.white)
                            .lineLimit(2)
                    }

                    Spacer(minLength: 8)

                    Image(systemName: match.isCompleted ? "trophy.fill" : "sportscourt.fill")
                        .font(.title2)
                        .foregroundStyle(match.isCompleted ? .yellow : .white.opacity(0.9))
                        .padding(10)
                        .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 14))
                }

                if let banner = match.winnerBannerText {
                    HStack(spacing: 6) {
                        Image(systemName: "crown.fill")
                            .font(.caption)
                            .foregroundStyle(.yellow)
                        Text(banner)
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.18), in: Capsule())
                }

                VStack(spacing: 8) {
                    ForEach(Array(rankedEntries.prefix(5).enumerated()), id: \.element.id) { index, entry in
                        let isWinner = match.isHighlightedWinner(entry)
                        HStack(spacing: 10) {
                            Text("#\(index + 1)")
                                .font(.caption.weight(.heavy))
                                .foregroundStyle(index == 0 ? .yellow : .white.opacity(0.75))
                                .frame(width: 24, alignment: .leading)

                            TeamBadgeIcon(
                                name: entry.teamName,
                                symbolName: entry.symbolName,
                                tint: .white,
                                size: 30,
                                cornerRadius: 8
                            )

                            Text(entry.teamName)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)

                            if isWinner {
                                Image(systemName: "crown.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.yellow)
                            }

                            Spacer(minLength: 4)

                            Text("\(entry.score)")
                                .font(.system(.title3, design: .rounded).weight(.heavy))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            Color.white.opacity(isWinner ? 0.24 : 0.14),
                            in: RoundedRectangle(cornerRadius: 12)
                        )
                    }
                }

                Spacer(minLength: 6)

                HStack {
                    Label("Tally: It", systemImage: "sportscourt.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.white.opacity(0.78))
                    Spacer()
                    Text((match.completedAt ?? Date()).formatted(date: .abbreviated, time: .omitted))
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

struct ShareMatchRecapSheet: View {
    @Environment(\.dismiss) private var dismiss
    let match: Match

    @State private var renderedImage: Image?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                ShareableMatchCardView(match: match)
                    .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
                    .scaleEffect(0.88)

                if let renderedImage {
                    ShareLink(
                        item: renderedImage,
                        preview: SharePreview("\(match.gameTypeName) Scoreboard", image: renderedImage)
                    ) {
                        Label("Share Scoreboard Card", systemImage: "square.and.arrow.up")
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
                let renderer = ImageRenderer(content: ShareableMatchCardView(match: match))
                renderer.scale = 3.0
                if let uiImage = renderer.uiImage {
                    renderedImage = Image(uiImage: uiImage)
                }
            }
        }
        .presentationDetents([.large])
    }
}

// MARK: - 2. Shareable Standings Leaderboard Card & Sheet

struct ShareableStandingsCardView: View {
    let categoryName: String
    let matchCount: Int
    let standings: [TeamStandingRow]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.indigo.opacity(0.94),
                    Color.blue.opacity(0.75),
                    Color(red: 0.08, green: 0.10, blue: 0.16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("STANDINGS • \(matchCount) \(matchCount == 1 ? "MATCH" : "MATCHES")")
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(.white.opacity(0.82))
                            .tracking(1.1)
                        Text(categoryName)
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
                    ForEach(Array(standings.prefix(5).enumerated()), id: \.element.id) { index, row in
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
                                            .background(Color.orange.opacity(0.32), in: Capsule())
                                            .foregroundStyle(.white)
                                    }
                                }
                                Text("Avg \(String(format: "%.1f", row.averageScore)) pts • \(row.totalPoints) total")
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.76))
                            }

                            Spacer(minLength: 4)

                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(row.wins)-\(row.losses)" + (row.ties > 0 ? "-\(row.ties)" : ""))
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
                    Label("Tally: It", systemImage: "sportscourt.fill")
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

struct ShareStandingsCardSheet: View {
    @Environment(\.dismiss) private var dismiss
    let categoryName: String
    let matchCount: Int
    let standings: [TeamStandingRow]

    @State private var renderedImage: Image?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                ShareableStandingsCardView(
                    categoryName: categoryName,
                    matchCount: matchCount,
                    standings: standings
                )
                .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
                .scaleEffect(0.88)

                if let renderedImage {
                    ShareLink(
                        item: renderedImage,
                        preview: SharePreview("\(categoryName) Standings", image: renderedImage)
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
            .navigationTitle("Share Standings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear {
                let card = ShareableStandingsCardView(
                    categoryName: categoryName,
                    matchCount: matchCount,
                    standings: standings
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
