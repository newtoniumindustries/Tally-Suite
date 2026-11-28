import SwiftUI
import UIKit

/// High-resolution shareable milestone card rendered via `ImageRenderer` for `ShareLink`
/// (requires zero Photo Library or external permissions).
struct ShareableTimerCardView: View {
    let title: String
    let symbolName: String
    let themeColor: Color
    let snap: CountdownSnapshot

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    themeColor.opacity(0.92),
                    themeColor.opacity(0.68),
                    Color(red: 0.08, green: 0.10, blue: 0.16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.white.opacity(0.22))
                            .frame(width: 56, height: 56)

                        if CountdownIconCatalog.isEmoji(symbolName) {
                            Text(symbolName)
                                .font(.system(size: 32))
                        } else {
                            Image(systemName: symbolName)
                                .font(.system(size: 26, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(snap.mode.displayName.uppercased())
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(.white.opacity(0.82))
                            .tracking(1.2)
                        Text(title)
                            .font(.title2.bold())
                            .foregroundStyle(.white)
                            .lineLimit(2)
                    }

                    Spacer(minLength: 0)
                }

                Spacer(minLength: 8)

                VStack(alignment: .leading, spacing: 8) {
                    Text(snap.primaryHeadline)
                        .font(.system(size: 46, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)

                    Text(subtitleText)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))
                }

                if let streak = snap.streak {
                    HStack(spacing: 12) {
                        shareStatPill(value: "\(streak.currentStreak)d", label: "Current")
                        shareStatPill(value: "\(streak.longestStreak)d", label: "Best")
                        shareStatPill(value: "\(streak.totalCompletedDays)", label: "Total")
                        shareStatPill(value: "\(Int((streak.completionRate * 100).rounded()))%", label: "Rate")
                    }
                } else if let progress = snap.progress {
                    VStack(alignment: .leading, spacing: 6) {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.24))
                                Capsule()
                                    .fill(Color.white)
                                    .frame(width: max(8, geo.size.width * progress))
                            }
                        }
                        .frame(height: 10)

                        HStack {
                            Text("\(CountdownCalculator.formatProgressPercent(progress, isComplete: snap.isComplete)) complete")
                                .font(.caption.bold())
                                .foregroundStyle(.white.opacity(0.9))
                            Spacer()
                            if let target = snap.effectiveTargetDate {
                                Text(target.formatted(date: .abbreviated, time: snap.isAllDay ? .omitted : .shortened))
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.8))
                            }
                        }
                    }
                }

                Spacer(minLength: 8)

                HStack {
                    Label("Tally: Count", systemImage: "timer")
                        .font(.caption.bold())
                        .foregroundStyle(.white.opacity(0.75))
                    Spacer()
                    Text(Date().formatted(date: .abbreviated, time: .omitted))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.65))
                }
            }
            .padding(28)
        }
        .frame(width: 360, height: 360)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var subtitleText: String {
        switch snap.mode {
        case .countdown:
            if snap.isComplete { return "Countdown reached!" }
            if let target = snap.effectiveTargetDate {
                return "Until \(target.formatted(date: .long, time: snap.isAllDay ? .omitted : .shortened))"
            }
            return "Countdown in progress"
        case .countup:
            if snap.isComplete { return "Goal milestone achieved!" }
            return "Since \(snap.effectiveStartDate.formatted(date: .long, time: .omitted))"
        case .streak:
            if let streak = snap.streak {
                return "\(WeekdayMask.summaryLabel(for: streak.activeWeekdaysMask)) • \(streak.isCompletedToday ? "Checked in today" : "Keep it going")"
            }
            return "Daily Streak"
        }
    }

    private func shareStatPill(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(.headline, design: .rounded).weight(.heavy))
                .foregroundStyle(.white)
                .monospacedDigit()
            Text(label.uppercased())
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.white.opacity(0.75))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 10))
    }
}

@MainActor
enum TimerCardImageRenderer {
    static func renderImage(
        title: String,
        symbolName: String,
        themeColor: Color,
        snap: CountdownSnapshot
    ) -> Image? {
        let card = ShareableTimerCardView(
            title: title,
            symbolName: symbolName,
            themeColor: themeColor,
            snap: snap
        )
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3.0
        guard let uiImage = renderer.uiImage else { return nil }
        return Image(uiImage: uiImage)
    }
}
