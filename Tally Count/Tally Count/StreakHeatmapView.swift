import SwiftUI

/// Compact 12-week (84-day) GitHub-style contribution heatmap and consistency summary for Daily Streaks.
struct StreakHeatmapView: View {
    let streak: StreakSnapshot
    let tintColor: Color

    private let weekdayLabels = ["S", "M", "T", "W", "T", "F", "S"]

    private var weeks: [[StreakDayStatus]] {
        let days = streak.heatmapDays
        guard days.count == 84 else { return [] }
        return stride(from: 0, to: 84, by: 7).map { start in
            Array(days[start..<min(start + 7, days.count)])
        }
    }

    private var completionPercentText: String {
        let pct = Int((streak.completionRate * 100).rounded())
        return "\(pct)%"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Label("12-Week Consistency", systemImage: "square.grid.3x3.fill")
                    .font(.subheadline.bold())
                    .foregroundStyle(tintColor)

                Spacer()

                Text("\(completionPercentText) rate")
                    .font(.caption.bold().monospacedDigit())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(tintColor.opacity(0.15), in: Capsule())
                    .foregroundStyle(tintColor)
            }

            HStack(alignment: .top, spacing: 6) {
                VStack(spacing: 4) {
                    ForEach(Array(weekdayLabels.enumerated()), id: \.offset) { idx, letter in
                        Text(idx % 2 == 1 ? letter : "")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 12, height: 14)
                    }
                }

                HStack(spacing: 4) {
                    ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                        VStack(spacing: 4) {
                            ForEach(week) { day in
                                heatmapCell(for: day)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }

            HStack(spacing: 10) {
                legendItem(color: tintColor, label: "Done")
                legendItem(color: .cyan, label: "Freeze")
                legendOutlineItem(label: "Rest")
                Spacer()
                Text(WeekdayMask.summaryLabel(for: streak.activeWeekdaysMask))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "12-week consistency, \(completionPercentText) completion rate, schedule \(WeekdayMask.summaryLabel(for: streak.activeWeekdaysMask)), \(streak.totalCompletedDays) days completed, \(streak.totalFrozenDays) freeze days"
        )
    }

    @ViewBuilder
    private func heatmapCell(for day: StreakDayStatus) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3)
        if !day.isEditable {
            shape
                .fill(Color.clear)
                .overlay(shape.stroke(Color.secondary.opacity(0.10), lineWidth: 0.75))
                .frame(height: 14)
        } else if day.isCompleted {
            shape
                .fill(tintColor)
                .overlay(shape.stroke(day.isToday ? Color.primary.opacity(0.6) : Color.clear, lineWidth: 1))
                .frame(height: 14)
        } else if day.isFrozen {
            shape
                .fill(Color.cyan.opacity(0.75))
                .overlay(shape.stroke(day.isToday ? Color.primary.opacity(0.6) : Color.clear, lineWidth: 1))
                .frame(height: 14)
        } else if day.isScheduledRestDay {
            shape
                .fill(Color.clear)
                .overlay(shape.stroke(Color.secondary.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [2, 2])))
                .frame(height: 14)
        } else {
            shape
                .fill(Color(.tertiarySystemFill))
                .overlay(shape.stroke(day.isToday ? tintColor : Color.clear, lineWidth: 1.25))
                .frame(height: 14)
        }
    }

    private func legendItem(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 10, height: 10)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func legendOutlineItem(label: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2)
                .stroke(Color.secondary.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                .frame(width: 10, height: 10)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}
