#if canImport(ActivityKit)
import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct TallyItLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TallyItActivityAttributes.self) { context in
            LockScreenMatchActivityView(context: context)
                .activityBackgroundTint(Color(.secondarySystemBackground).opacity(0.92))
                .activitySystemActionForegroundColor(.blue)
                .widgetURL(TallyItDeepLink.match(context.attributes.matchID).url)
        } dynamicIsland: { context in
            let state = context.state
            let lead = state.teams.first
            let second = state.teams.dropFirst().first
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.attributes.gameTypeName)
                            .font(.caption.bold())
                            .lineLimit(1)
                        Text(state.roundBadge)
                            .font(.caption2.bold())
                            .foregroundStyle(state.isCompleted ? .green : .blue)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if state.trackRounds && !state.isCompleted {
                        Button(intent: AdvanceRoundIntent(matchID: context.attributes.matchID)) {
                            Label("Next", systemImage: "arrow.right")
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.blue, in: Capsule())
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    } else if state.isCompleted {
                        Text("Final")
                            .font(.caption2.bold())
                            .foregroundStyle(.green)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        ForEach(state.teams.prefix(3)) { team in
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(team.resolvedColor.color)
                                    .frame(width: 8, height: 8)
                                Text(team.name)
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                if state.trackDealer && state.dealerEntryID == team.entryID {
                                    Text("D")
                                        .font(.system(size: 9, weight: .heavy))
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 1)
                                        .background(Color.orange.opacity(0.22), in: Capsule())
                                        .foregroundStyle(.orange)
                                }
                                Spacer(minLength: 4)
                                Text("\(team.score)")
                                    .font(.system(.subheadline, design: .rounded).weight(.heavy))
                                    .monospacedDigit()
                                if !state.isCompleted {
                                    Button(
                                        intent: AdjustTeamScoreIntent(
                                            matchID: context.attributes.matchID,
                                            entryID: team.entryID,
                                            delta: state.primaryIncrement
                                        )
                                    ) {
                                        Text("+\(state.primaryIncrement)")
                                            .font(.caption2.bold().monospacedDigit())
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(team.resolvedColor.color.opacity(0.2), in: Capsule())
                                            .foregroundStyle(team.resolvedColor.color)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            } compactLeading: {
                if let lead {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(lead.resolvedColor.color)
                            .frame(width: 7, height: 7)
                        Text("\(lead.score)")
                            .font(.caption2.bold().monospacedDigit())
                    }
                } else {
                    Image(systemName: "sportscourt.fill")
                        .font(.caption2)
                }
            } compactTrailing: {
                if let second {
                    HStack(spacing: 4) {
                        Text("\(second.score)")
                            .font(.caption2.bold().monospacedDigit())
                        Circle()
                            .fill(second.resolvedColor.color)
                            .frame(width: 7, height: 7)
                    }
                } else {
                    Text(state.roundBadge)
                        .font(.caption2.bold())
                        .foregroundStyle(.blue)
                }
            } minimal: {
                if let lead {
                    Text("\(lead.score)")
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(lead.resolvedColor.color)
                } else {
                    Image(systemName: "sportscourt.fill")
                        .font(.caption2)
                }
            }
            .widgetURL(TallyItDeepLink.match(context.attributes.matchID).url)
        }
    }
}

private struct LockScreenMatchActivityView: View {
    let context: ActivityViewContext<TallyItActivityAttributes>

    var body: some View {
        let attrs = context.attributes
        let state = context.state

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(attrs.gameTypeName)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                Text("•")
                    .foregroundStyle(.secondary)
                Text(state.roundBadge)
                    .font(.caption.bold())
                    .foregroundStyle(state.isCompleted ? .green : .blue)
                if let target = state.targetScore, target > 0 {
                    Text("(Goal \(target))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 4)

                if state.trackRounds && !state.isCompleted {
                    Button(intent: AdvanceRoundIntent(matchID: attrs.matchID)) {
                        HStack(spacing: 3) {
                            Text("Next Round")
                            Image(systemName: "arrow.right")
                        }
                        .font(.caption2.bold())
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.blue, in: Capsule())
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            }

            if let banner = state.winnerBannerText {
                HStack(spacing: 5) {
                    Image(systemName: "trophy.fill")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                    Text(banner)
                        .font(.caption2.bold())
                        .lineLimit(1)
                }
                .foregroundStyle(.green)
            }

            VStack(spacing: 6) {
                ForEach(state.teams.prefix(3)) { team in
                    HStack(spacing: 8) {
                        TeamBadgeIcon(
                            name: team.name,
                            symbolName: team.symbolName,
                            tint: team.resolvedColor.color,
                            size: 24,
                            cornerRadius: 6
                        )

                        HStack(spacing: 4) {
                            if team.isWinner {
                                Image(systemName: "crown.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                            }
                            Text(team.name)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            if state.trackDealer && state.dealerEntryID == team.entryID {
                                Text("DEALER")
                                    .font(.system(size: 8, weight: .heavy))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(Color.orange.opacity(0.18), in: Capsule())
                                    .foregroundStyle(.orange)
                            }
                        }

                        Spacer(minLength: 4)

                        Text("\(team.score)")
                            .font(.system(.headline, design: .rounded).weight(.heavy))
                            .monospacedDigit()
                            .foregroundStyle(team.isWinner ? .green : .primary)

                        if !state.isCompleted {
                            Button(
                                intent: AdjustTeamScoreIntent(
                                    matchID: attrs.matchID,
                                    entryID: team.entryID,
                                    delta: state.primaryIncrement
                                )
                            ) {
                                Text("+\(state.primaryIncrement)")
                                    .font(.caption2.bold().monospacedDigit())
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(team.resolvedColor.color.opacity(0.18), in: Capsule())
                                    .foregroundStyle(team.resolvedColor.color)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
#endif
