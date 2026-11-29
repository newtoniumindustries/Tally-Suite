import Charts
import SwiftUI
import TallyCore

struct CanastaProgressionPoint: Identifiable {
    let id: String
    let teamKey: String
    let round: Int
    let score: Int
}

struct CanastaScoreChartView: View {
    let game: CanastaGame
    @Binding var isExpanded: Bool

    private var slots: [CanastaTeamSlot] {
        game.activeTeamSlots
    }

    private var sortedRounds: [Round] {
        game.sortedRounds
    }

    private var chartPoints: [CanastaProgressionPoint] {
        var points: [CanastaProgressionPoint] = []
        for slot in slots {
            let key = "slot_\(slot.rawValue)"
            var running = 0
            points.append(
                CanastaProgressionPoint(id: "\(key)_0", teamKey: key, round: 0, score: 0)
            )
            for (index, round) in sortedRounds.enumerated() {
                running = TallyMath.add(running, round.total(for: slot))
                points.append(
                    CanastaProgressionPoint(
                        id: "\(key)_\(index + 1)",
                        teamKey: key,
                        round: index + 1,
                        score: running
                    )
                )
            }
        }
        return points
    }

    var body: some View {
        let domainKeys = slots.map { "slot_\($0.rawValue)" }
        let rangeColors = slots.map { game.teamColor(for: $0).color }
        let xMax = max(1, sortedRounds.count)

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
                    if game.targetScore > 0 {
                        RuleMark(y: .value("Target", game.targetScore))
                            .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                            .foregroundStyle(.secondary.opacity(0.7))
                            .annotation(position: .top, alignment: .trailing) {
                                Text("Goal \(game.targetScore)")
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
                .chartXScale(domain: 0...xMax)
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: min(xMax + 1, 6))) { value in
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
                .frame(height: 175)
                .accessibilityLabel("Cumulative Canasta score progression chart across \(sortedRounds.count) rounds")

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(slots) { slot in
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(game.teamColor(for: slot).color)
                                    .frame(width: 9, height: 9)
                                Text(game.teamName(for: slot))
                                    .font(.caption2.weight(.semibold))
                                    .lineLimit(1)
                                Text("\(game.teamTotal(for: slot))")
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
