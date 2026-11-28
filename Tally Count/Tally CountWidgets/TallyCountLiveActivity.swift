#if canImport(ActivityKit)
import ActivityKit
import SwiftUI
import WidgetKit

struct TallyCountLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TallyCountActivityAttributes.self) { context in
            LockScreenLiveActivityView(context: context)
                .activityBackgroundTint(context.attributes.colorTheme.color.opacity(0.14))
                .activitySystemActionForegroundColor(context.attributes.colorTheme.color)
                .widgetURL(TallyCountDeepLink.item(context.attributes.timerID).url)
        } dynamicIsland: { context in
            let tint = context.attributes.colorTheme.color
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 8) {
                        CountdownBadgeIcon(
                            icon: context.attributes.symbolName,
                            tint: tint,
                            size: 32,
                            cornerRadius: 8
                        )
                        VStack(alignment: .leading, spacing: 1) {
                            Text(context.attributes.title)
                                .font(.caption.bold())
                                .lineLimit(1)
                            Text(context.attributes.mode.displayName)
                                .font(.caption2)
                                .foregroundStyle(tint)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    liveTimerText(attributes: context.attributes, state: state, compact: false)
                        .font(.system(.headline, design: .rounded).weight(.heavy))
                        .monospacedDigit()
                        .foregroundStyle(state.isComplete ? .green : .primary)
                        .multilineTextAlignment(.trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        if state.hasTargetDate && state.targetDate > state.startDate {
                            ProgressView(
                                timerInterval: state.startDate...state.targetDate,
                                countsDown: context.attributes.mode == .countdown
                            ) {
                                EmptyView()
                            } currentValueLabel: {
                                EmptyView()
                            }
                            .tint(tint)
                        }

                        HStack {
                            if state.hasTargetDate {
                                Text(
                                    context.attributes.mode == .countdown
                                        ? "Target: \(state.targetDate.formatted(date: .abbreviated, time: context.attributes.isAllDay ? .omitted : .shortened))"
                                        : "Goal: \(state.targetDate.formatted(date: .abbreviated, time: context.attributes.isAllDay ? .omitted : .shortened))"
                                )
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            } else {
                                Text("Started \(state.startDate.formatted(date: .abbreviated, time: .omitted))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("Tally: Count")
                                .font(.caption2.bold())
                                .foregroundStyle(tint)
                        }
                    }
                }
            } compactLeading: {
                compactIcon(attributes: context.attributes, tint: tint)
            } compactTrailing: {
                liveTimerText(attributes: context.attributes, state: state, compact: true)
                    .font(.caption2.bold().monospacedDigit())
                    .foregroundStyle(state.isComplete ? .green : tint)
            } minimal: {
                compactIcon(attributes: context.attributes, tint: tint)
            }
            .widgetURL(TallyCountDeepLink.item(context.attributes.timerID).url)
        }
    }

    @ViewBuilder
    private func compactIcon(attributes: TallyCountActivityAttributes, tint: Color) -> some View {
        if CountdownIconCatalog.isEmoji(attributes.symbolName) {
            Text(attributes.symbolName)
                .font(.caption)
        } else {
            Image(systemName: attributes.symbolName)
                .font(.caption.bold())
                .foregroundStyle(tint)
        }
    }

    @ViewBuilder
    private func liveTimerText(
        attributes: TallyCountActivityAttributes,
        state: TallyCountActivityAttributes.ContentState,
        compact: Bool
    ) -> some View {
        let now = Date()
        if state.isComplete || (state.hasTargetDate && state.targetDate <= now) {
            Text("Done")
        } else if attributes.mode == .countdown {
            let remaining = state.targetDate.timeIntervalSince(now)
            if remaining <= 86_400 {
                Text(timerInterval: now...state.targetDate, countsDown: true)
            } else if compact {
                let days = Int(ceil(remaining / 86_400))
                Text("\(days)d")
            } else {
                let breakdown = CountdownDurationBreakdown(totalSeconds: Int(ceil(remaining)))
                let md = CountdownCalculator.calendarMonthsAndDays(from: now, to: state.targetDate)
                Text(
                    breakdown.formatted(
                        style: state.displayUnitStyle,
                        isAllDay: attributes.isAllDay,
                        monthsComponent: md.months,
                        daysAfterMonths: md.days
                    )
                )
            }
        } else {
            // Count Up
            if state.startDate > now {
                Text(timerInterval: now...state.startDate, countsDown: true)
            } else if compact {
                let elapsed = max(0, now.timeIntervalSince(state.startDate))
                if elapsed < 86_400 {
                    Text(state.startDate, style: .timer)
                } else {
                    Text("\(Int(elapsed / 86_400))d")
                }
            } else {
                Text(state.startDate, style: .timer)
            }
        }
    }
}

private struct LockScreenLiveActivityView: View {
    let context: ActivityViewContext<TallyCountActivityAttributes>

    var body: some View {
        let attrs = context.attributes
        let state = context.state
        let tint = attrs.colorTheme.color
        let now = Date()

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                CountdownBadgeIcon(icon: attrs.symbolName, tint: tint, size: 36, cornerRadius: 9)

                VStack(alignment: .leading, spacing: 2) {
                    Text(attrs.title)
                        .font(.headline)
                        .lineLimit(1)

                    if state.hasTargetDate {
                        Text(
                            attrs.mode == .countdown
                                ? "Until \(state.targetDate.formatted(date: .abbreviated, time: attrs.isAllDay ? .omitted : .shortened))"
                                : "Goal \(state.targetDate.formatted(date: .abbreviated, time: attrs.isAllDay ? .omitted : .shortened))"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    } else {
                        Text("Counting up since \(state.startDate.formatted(date: .abbreviated, time: .omitted))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 6)

                Group {
                    if state.isComplete || (state.hasTargetDate && state.targetDate <= now) {
                        Text("Reached!")
                            .foregroundStyle(.green)
                    } else if attrs.mode == .countdown {
                        let remaining = state.targetDate.timeIntervalSince(now)
                        if remaining <= 86_400 {
                            Text(timerInterval: now...state.targetDate, countsDown: true)
                        } else {
                            let breakdown = CountdownDurationBreakdown(totalSeconds: Int(ceil(remaining)))
                            let md = CountdownCalculator.calendarMonthsAndDays(from: now, to: state.targetDate)
                            Text(
                                breakdown.formatted(
                                    style: state.displayUnitStyle,
                                    isAllDay: attrs.isAllDay,
                                    monthsComponent: md.months,
                                    daysAfterMonths: md.days
                                )
                            )
                        }
                    } else if state.startDate > now {
                        Text(timerInterval: now...state.startDate, countsDown: true)
                    } else {
                        Text(state.startDate, style: .timer)
                    }
                }
                .font(.system(.title3, design: .rounded).weight(.heavy))
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
            }

            if state.hasTargetDate && state.targetDate > state.startDate {
                ProgressView(
                    timerInterval: state.startDate...state.targetDate,
                    countsDown: attrs.mode == .countdown
                ) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .tint(tint)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
#endif
