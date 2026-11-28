import Charts
import SwiftUI
import TallyCore

struct ScoreProgressionPoint: Identifiable {
    let id: String
    let teamKey: String
    let teamName: String
    let round: Int
    let score: Int
}

struct ScoreProgressionChartView: View {
    let match: Match
    @Binding var isExpanded: Bool

    private var entries: [MatchScoreEntry] {
        match.sortedEntries
    }

    private var maxCompletedRound: Int {
        match.completedRoundCount
    }

    private var hasLiveCurrentRoundPoints: Bool {
        !match.isCompleted && entries.contains(where: { $0.currentRoundDelta != 0 })
    }

    private var chartPoints: [ScoreProgressionPoint] {
        var points: [ScoreProgressionPoint] = []
        let completedRounds = maxCompletedRound

        for entry in entries {
            let key = entry.id.uuidString
            var running = 0
            points.append(
                ScoreProgressionPoint(
                    id: "\(key)_0",
                    teamKey: key,
                    teamName: entry.teamName,
                    round: 0,
                    score: 0
                )
            )

            for r in 0..<completedRounds {
                let delta = r < entry.roundHistory.count ? entry.roundHistory[r] : 0
                running = TallyMath.add(running, delta)
                points.append(
                    ScoreProgressionPoint(
                        id: "\(key)_\(r + 1)",
                        teamKey: key,
                        teamName: entry.teamName,
                        round: r + 1,
                        score: running
                    )
                )
            }

            if hasLiveCurrentRoundPoints {
                let liveScore = TallyMath.add(running, entry.currentRoundDelta)
                points.append(
                    ScoreProgressionPoint(
                        id: "\(key)_live",
                        teamKey: key,
                        teamName: entry.teamName,
                        round: completedRounds + 1,
                        score: liveScore
                    )
                )
            }
        }
        return points
    }

    var body: some View {
        let domainKeys = entries.map { $0.id.uuidString }
        let rangeColors = entries.map { $0.resolvedColor.color }
        let totalXMax = max(1, maxCompletedRound + (hasLiveCurrentRoundPoints ? 1 : 0))

        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation { isExpanded.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Label("Score Progression", systemImage: "chart.xyaxis.line")
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            if isExpanded {
                Divider()

                Chart {
                    if let target = match.targetScore, target > 0 {
                        RuleMark(y: .value("Goal", target))
                            .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                            .foregroundStyle(.secondary.opacity(0.7))
                            .annotation(position: .top, alignment: .trailing) {
                                Text("Goal \(target)")
                                    .font(.caption2.bold())
                                    .foregroundStyle(.secondary)
                            }
                    }

                    ForEach(chartPoints) { point in
                        LineMark(
                            x: .value("Round", point.round),
                            y: .value("Score", point.score),
                            series: .value("Team", point.teamKey)
                        )
                        .foregroundStyle(by: .value("Team", point.teamKey))
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))

                        PointMark(
                            x: .value("Round", point.round),
                            y: .value("Score", point.score)
                        )
                        .foregroundStyle(by: .value("Team", point.teamKey))
                        .symbolSize(26)
                    }
                }
                .chartForegroundStyleScale(domain: domainKeys, range: rangeColors)
                .chartLegend(.hidden)
                .chartXScale(domain: 0...totalXMax)
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: min(totalXMax + 1, 6))) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let roundVal = value.as(Int.self) {
                                Text(roundVal == 0 ? "Start" : "R\(roundVal)")
                                    .font(.caption2)
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading)
                }
                .frame(height: 185)
                .accessibilityLabel("Cumulative score progression chart across \(maxCompletedRound) completed rounds")

                // Custom compact legend matching team badges/colors
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(entries) { entry in
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(entry.resolvedColor.color)
                                    .frame(width: 9, height: 9)
                                Text(entry.teamName)
                                    .font(.caption2.weight(.semibold))
                                    .lineLimit(1)
                                Text("\(entry.score)")
                                    .font(.caption2.bold().monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}
