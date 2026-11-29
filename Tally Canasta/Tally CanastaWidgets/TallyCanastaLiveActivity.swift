#if canImport(ActivityKit)
import ActivityKit
import SwiftUI
import WidgetKit

struct TallyCanastaLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TallyCanastaActivityAttributes.self) { context in
            CanastaLockScreenBannerView(
                attributes: context.attributes,
                state: context.state
            )
            .widgetURL(TallyCanastaDeepLink.game(context.attributes.gameID).url)
            .activityBackgroundTint(Color(.secondarySystemBackground))
            .activitySystemActionForegroundColor(.primary)
        } dynamicIsland: { context in
            let state = context.state
            let lead = state.teams.max(by: { $0.total < $1.total }) ?? state.teams.first
            let leadColor = lead?.resolvedColor.color ?? .blue
            let compactScores = state.teams.prefix(2).map { "\($0.total)" }.joined(separator: "–")

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.attributes.ruleLabel)
                            .font(.caption.bold())
                            .lineLimit(1)
                        Text("Goal \(state.targetScore)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    Text(state.statusBadge)
                        .font(.caption2.weight(.heavy))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            (state.winner != nil ? Color.green : Color.accentColor).opacity(0.2),
                            in: Capsule()
                        )
                        .foregroundStyle(state.winner != nil ? .green : .accentColor)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            ForEach(state.teams) { team in
                                VStack(spacing: 2) {
                                    HStack(spacing: 3) {
                                        Circle()
                                            .fill(team.resolvedColor.color)
                                            .frame(width: 6, height: 6)
                                        Text(team.name)
                                            .font(.caption2.bold())
                                            .lineLimit(1)
                                        if state.dealerSlotRaw == team.slotRaw {
                                            Text("D")
                                                .font(.system(size: 8, weight: .heavy))
                                                .padding(.horizontal, 4)
                                                .background(team.resolvedColor.color.opacity(0.22), in: Capsule())
                                                .foregroundStyle(team.resolvedColor.color)
                                        }
                                    }
                                    Text("\(team.total)")
                                        .font(.system(.headline, design: .rounded).weight(.heavy))
                                        .monospacedDigit()
                                    Text("Meld \(team.openingMeld)")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(team.resolvedColor.color)
                                        .monospacedDigit()
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                                .background(team.resolvedColor.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                            }
                        }

                        if state.winner == nil {
                            Link(destination: TallyCanastaDeepLink.newRound(gameID: context.attributes.gameID).url) {
                                Label("Record Round", systemImage: "plus.circle.fill")
                                    .font(.caption2.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(Color.accentColor, in: Capsule())
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: "suit.club.fill")
                    .font(.caption)
                    .foregroundStyle(leadColor)
            } compactTrailing: {
                Text(compactScores)
                    .font(.caption2.weight(.heavy).monospacedDigit())
                    .lineLimit(1)
            } minimal: {
                Image(systemName: "suit.club.fill")
                    .font(.caption2)
                    .foregroundStyle(leadColor)
            }
            .widgetURL(TallyCanastaDeepLink.game(context.attributes.gameID).url)
        }
    }
}

private struct CanastaLockScreenBannerView: View {
    let attributes: TallyCanastaActivityAttributes
    let state: TallyCanastaActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "suit.club.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
                Text("\(attributes.ruleLabel) • Target \(state.targetScore)")
                    .font(.caption.bold())
                    .lineLimit(1)
                    .monospacedDigit()

                Spacer(minLength: 4)

                if state.winner == nil {
                    Link(destination: TallyCanastaDeepLink.newRound(gameID: attributes.gameID).url) {
                        Label("Record Round", systemImage: "plus")
                            .font(.caption2.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.accentColor, in: Capsule())
                            .foregroundStyle(.white)
                    }
                } else {
                    Text(state.statusBadge)
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.2), in: Capsule())
                        .foregroundStyle(.green)
                }
            }

            HStack(spacing: 8) {
                ForEach(state.teams) { team in
                    let isDealer = state.dealerSlotRaw == team.slotRaw
                    let progress = state.targetScore > 0
                        ? min(max(Double(team.total) / Double(state.targetScore), 0), 1)
                        : 0
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            TeamBadgeIcon(
                                name: team.name,
                                symbolName: team.symbolName,
                                tint: team.resolvedColor.color,
                                size: 20,
                                cornerRadius: 5
                            )
                            Text(team.name)
                                .font(.caption.bold())
                                .lineLimit(1)
                            if isDealer {
                                Text("D")
                                    .font(.system(size: 8, weight: .heavy))
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(team.resolvedColor.color.opacity(0.22), in: Capsule())
                                    .foregroundStyle(team.resolvedColor.color)
                            }
                            Spacer(minLength: 2)
                            Text("\(team.total)")
                                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                                .monospacedDigit()
                        }

                        HStack(spacing: 6) {
                            Text("Meld \(team.openingMeld)")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(team.resolvedColor.color)
                                .monospacedDigit()
                            ProgressView(value: progress)
                                .tint(team.resolvedColor.color)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(8)
                    .background(team.resolvedColor.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}
#endif
