import SwiftUI

private enum CalendarEditAction: String, CaseIterable, Identifiable {
    case checkIn = "Check In"
    case freeze = "Freeze Day"

    var id: String { rawValue }
}

/// Month-by-month interactive streak history calendar allowing users to toggle check-ins
/// OR mark Freeze/Rest days for any date from `startDate` through `today`.
struct StreakCalendarView: View {
    let startDay: Date
    let today: Date
    let completedDayKeys: Set<String>
    let frozenDayKeys: Set<String>
    let activeWeekdaysMask: Int
    let tintColor: Color
    let onToggleDay: (Date) -> Void
    let onToggleFreezeDay: (Date) -> Void

    @State private var displayedMonth: Date
    @State private var editAction: CalendarEditAction = .checkIn

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    init(
        startDay: Date,
        today: Date,
        completedDayKeys: [String],
        frozenDayKeys: [String] = [],
        activeWeekdaysMask: Int = WeekdayMask.allDays,
        tintColor: Color,
        onToggleDay: @escaping (Date) -> Void,
        onToggleFreezeDay: @escaping (Date) -> Void = { _ in }
    ) {
        self.startDay = Calendar.current.startOfDay(for: startDay)
        self.today = Calendar.current.startOfDay(for: today)
        self.completedDayKeys = Set(completedDayKeys)
        self.frozenDayKeys = Set(frozenDayKeys)
        self.activeWeekdaysMask = WeekdayMask.normalized(activeWeekdaysMask)
        self.tintColor = tintColor
        self.onToggleDay = onToggleDay
        self.onToggleFreezeDay = onToggleFreezeDay
        let monthStart = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: today)) ?? today
        self._displayedMonth = State(initialValue: monthStart)
    }

    private var earliestMonth: Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: startDay)) ?? startDay
    }

    private var latestMonth: Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
    }

    private var canGoBack: Bool {
        displayedMonth > earliestMonth
    }

    private var canGoForward: Bool {
        displayedMonth < latestMonth
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortWeekdaySymbols
        let first = max(0, calendar.firstWeekday - 1)
        return Array(symbols[first...]) + Array(symbols[..<first])
    }

    private var monthCells: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: displayedMonth),
              let firstOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: displayedMonth)) else {
            return []
        }

        let weekday = calendar.component(.weekday, from: firstOfMonth)
        let leadingEmpty = (weekday - calendar.firstWeekday + 7) % 7
        var cells: [Date?] = Array(repeating: nil, count: leadingEmpty)

        for day in range {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: firstOfMonth) {
                cells.append(calendar.startOfDay(for: date))
            }
        }
        return cells
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("History & Edit Past Days", systemImage: "calendar.badge.checkmark")
                    .font(.subheadline.bold())
                    .foregroundStyle(tintColor)
                Spacer()
            }

            Picker("Tap Mode", selection: $editAction) {
                ForEach(CalendarEditAction.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            HStack {
                Button {
                    if let prev = calendar.date(byAdding: .month, value: -1, to: displayedMonth) {
                        displayedMonth = prev
                    }
                } label: {
                    Image(systemName: "chevron.left.circle.fill")
                        .font(.title3)
                        .foregroundStyle(canGoBack ? tintColor : Color.secondary.opacity(0.35))
                }
                .disabled(!canGoBack)
                .buttonStyle(.plain)
                .accessibilityLabel("Previous month")

                Spacer()

                Text(displayedMonth.formatted(.dateTime.month(.wide).year()))
                    .font(.subheadline.bold())

                Spacer()

                Button {
                    if let next = calendar.date(byAdding: .month, value: 1, to: displayedMonth) {
                        displayedMonth = next
                    }
                } label: {
                    Image(systemName: "chevron.right.circle.fill")
                        .font(.title3)
                        .foregroundStyle(canGoForward ? tintColor : Color.secondary.opacity(0.35))
                }
                .disabled(!canGoForward)
                .buttonStyle(.plain)
                .accessibilityLabel("Next month")
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }

                ForEach(Array(monthCells.enumerated()), id: \.offset) { _, maybeDate in
                    if let day = maybeDate {
                        dayCell(for: day)
                    } else {
                        Color.clear.frame(height: 36)
                    }
                }
            }

            Text(
                editAction == .checkIn
                    ? "Tap any day from \(startDay.formatted(date: .abbreviated, time: .omitted)) through today to check in or undo."
                    : "Tap any day from \(startDay.formatted(date: .abbreviated, time: .omitted)) through today to freeze/rest and protect your streak."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private func dayCell(for day: Date) -> some View {
        let key = CountdownCalculator.dayKey(for: day, calendar: calendar)
        let isCompleted = completedDayKeys.contains(key)
        let isFrozen = !isCompleted && frozenDayKeys.contains(key)
        let isRestDay = !WeekdayMask.isActive(date: day, in: activeWeekdaysMask, calendar: calendar)
        let isToday = calendar.isDate(day, inSameDayAs: today)
        let isEditable = day >= startDay && day <= today
        let dayNumber = calendar.component(.day, from: day)

        return Button {
            switch editAction {
            case .checkIn:
                onToggleDay(day)
            case .freeze:
                onToggleFreezeDay(day)
            }
        } label: {
            ZStack {
                if isCompleted {
                    Circle()
                        .fill(tintColor)
                        .frame(width: 34, height: 34)
                } else if isFrozen {
                    Circle()
                        .fill(Color.cyan.opacity(0.24))
                        .frame(width: 34, height: 34)
                        .overlay(
                            Circle().stroke(Color.cyan, lineWidth: 1.5)
                        )
                } else if isEditable && isRestDay {
                    Circle()
                        .stroke(
                            isToday ? tintColor : Color.secondary.opacity(0.45),
                            style: StrokeStyle(lineWidth: isToday ? 2 : 1, dash: [3, 2])
                        )
                        .frame(width: 34, height: 34)
                } else {
                    Circle()
                        .fill(isEditable ? Color(.tertiarySystemFill) : Color.clear)
                        .frame(width: 34, height: 34)
                        .overlay(
                            Circle()
                                .stroke(isToday ? tintColor : Color.clear, lineWidth: 2)
                        )
                }

                if isCompleted {
                    Text("\(dayNumber)")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(.white)
                } else if isFrozen {
                    VStack(spacing: -1) {
                        Text("\(dayNumber)")
                            .font(.system(size: 10, weight: .bold).monospacedDigit())
                            .foregroundStyle(.cyan)
                        Image(systemName: "snowflake")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.cyan)
                    }
                } else {
                    Text("\(dayNumber)")
                        .font(.caption.monospacedDigit().weight(isToday ? .bold : .regular))
                        .foregroundStyle(isEditable ? Color.primary : Color.secondary.opacity(0.35))
                }
            }
            .frame(height: 36)
        }
        .buttonStyle(.plain)
        .disabled(!isEditable)
        .accessibilityLabel(accessibilityText(for: day, isCompleted: isCompleted, isFrozen: isFrozen, isRestDay: isRestDay, isEditable: isEditable))
    }

    private func accessibilityText(for day: Date, isCompleted: Bool, isFrozen: Bool, isRestDay: Bool, isEditable: Bool) -> String {
        let dateStr = day.formatted(date: .abbreviated, time: .omitted)
        if !isEditable { return "\(dateStr), Outside streak range" }
        if isCompleted { return "\(dateStr), Completed" }
        if isFrozen { return "\(dateStr), Frozen rest day" }
        if isRestDay { return "\(dateStr), Scheduled rest day" }
        return "\(dateStr), Not completed"
    }
}
