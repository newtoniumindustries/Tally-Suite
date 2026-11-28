import SwiftUI
import UIKit

enum GameToolTab: String, CaseIterable, Identifiable {
    case picker = "First Player"
    case dice = "Dice"
    case coin = "Coin"
    case timer = "Timer"

    var id: String { rawValue }
}

struct GameToolsSheet: View {
    @Environment(\.dismiss) private var dismiss

    let entries: [MatchScoreEntry]
    let currentDealerID: UUID?
    let canSetDealer: Bool
    var onSetDealer: (UUID) -> Void

    @State private var selectedTab: GameToolTab = .picker

    // Random First Player / Dealer
    @State private var pickedEntryID: UUID?
    @State private var pickerSpinCount = 0

    // Dice Roller
    @State private var dieSides: Int = 6
    @State private var diceCount: Int = 2
    @State private var rolledValues: [Int] = []
    @State private var rollCount = 0

    // Coin Flip
    @State private var coinIsHeads: Bool? = nil
    @State private var headsCount = 0
    @State private var tailsCount = 0
    @State private var flipCount = 0

    // Turn Countdown Timer
    @State private var timerDuration: Int = 60
    @State private var remainingSeconds: Int = 60
    @State private var timerEndDate: Date? = nil
    @State private var isTimerRunning = false
    @State private var timerFinished = false

    private let dieOptions = [4, 6, 8, 10, 12, 20]
    private let timerPresets: [(label: String, seconds: Int)] = [
        ("30s", 30),
        ("60s", 60),
        ("90s", 90),
        ("2m", 120)
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Picker("Tool", selection: $selectedTab) {
                    ForEach(GameToolTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                ScrollView {
                    VStack(spacing: 16) {
                        switch selectedTab {
                        case .picker:
                            firstPlayerTool
                        case .dice:
                            diceTool
                        case .coin:
                            coinTool
                        case .timer:
                            timerTool
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }
            }
            .padding(.top, 8)
            .navigationTitle("Game Tools")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task(id: isTimerRunning) {
                guard isTimerRunning else { return }
                while isTimerRunning && !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(200))
                    guard let endDate = timerEndDate else { break }
                    let left = max(0, Int(ceil(endDate.timeIntervalSinceNow)))
                    remainingSeconds = left
                    if left <= 0 {
                        isTimerRunning = false
                        timerEndDate = nil
                        timerFinished = true
                        UINotificationFeedbackGenerator().notificationOccurred(.warning)
                        break
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - 1. Random First Player / Dealer

    private var firstPlayerTool: some View {
        VStack(spacing: 16) {
            if let pickedID = pickedEntryID,
               let chosen = entries.first(where: { $0.id == pickedID }) {
                VStack(spacing: 10) {
                    TeamBadgeIcon(
                        name: chosen.teamName,
                        symbolName: chosen.symbolName,
                        tint: chosen.resolvedColor.color,
                        size: 56,
                        cornerRadius: 16
                    )
                    Text(chosen.teamName)
                        .font(.title2.bold())
                    Text("Goes first!")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if canSetDealer {
                        let alreadyDealer = currentDealerID == chosen.id
                        Button {
                            onSetDealer(chosen.id)
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        } label: {
                            Label(
                                alreadyDealer ? "Current Dealer" : "Set as Current Dealer",
                                systemImage: alreadyDealer ? "checkmark.circle.fill" : "person.crop.circle.badge.checkmark"
                            )
                            .font(.subheadline.bold())
                        }
                        .buttonStyle(.bordered)
                        .tint(chosen.resolvedColor.color)
                        .disabled(alreadyDealer)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .background(chosen.resolvedColor.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(chosen.resolvedColor.color.opacity(0.4), lineWidth: 1.5)
                )
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "person.2.wave.2.fill")
                        .font(.largeTitle)
                        .foregroundStyle(.tint)
                    Text("Pick a Random First Player")
                        .font(.headline)
                    Text("Fairly select who starts or deals from the \(entries.count) teams in this match.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
            }

            Button {
                guard !entries.isEmpty else { return }
                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                    pickedEntryID = entries.randomElement()?.id
                    pickerSpinCount += 1
                }
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            } label: {
                Label(
                    pickedEntryID == nil ? "Pick Random Team" : "Pick Again",
                    systemImage: "shuffle"
                )
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .disabled(entries.isEmpty)
        }
    }

    // MARK: - 2. Dice Roller

    private var diceTool: some View {
        VStack(spacing: 16) {
            VStack(spacing: 10) {
                HStack {
                    Text("Die Type")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                HStack(spacing: 6) {
                    ForEach(dieOptions, id: \.self) { sides in
                        let selected = dieSides == sides
                        Button("d\(sides)") {
                            dieSides = sides
                        }
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(selected ? Color.accentColor : Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
                        .foregroundStyle(selected ? .white : .primary)
                        .buttonStyle(.plain)
                    }
                }

                Stepper("Number of Dice: \(diceCount)", value: $diceCount, in: 1...6)
                    .font(.subheadline.weight(.medium))
            }
            .padding()
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))

            if !rolledValues.isEmpty {
                VStack(spacing: 12) {
                    Text("Total: \(rolledValues.reduce(0, +))")
                        .font(.system(.title, design: .rounded).weight(.heavy))
                        .monospacedDigit()
                        .contentTransition(.numericText())

                    HStack(spacing: 8) {
                        ForEach(Array(rolledValues.enumerated()), id: \.offset) { _, val in
                            Text("\(val)")
                                .font(.system(.title3, design: .rounded).weight(.heavy))
                                .monospacedDigit()
                                .frame(minWidth: 44, minHeight: 44)
                                .background(Color.accentColor.opacity(0.16), in: RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(.tint)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
            }

            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    rolledValues = (0..<diceCount).map { _ in Int.random(in: 1...dieSides) }
                    rollCount += 1
                }
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            } label: {
                Label("Roll \(diceCount)d\(dieSides)", systemImage: "dice.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    // MARK: - 3. Coin Flip

    private var coinTool: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: coinIsHeads == false
                                ? [Color.indigo, Color.blue]
                                : [Color.orange, Color.yellow],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 124, height: 124)
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 4)

                VStack(spacing: 4) {
                    Image(systemName: coinIsHeads == nil ? "dollarsign.circle" : (coinIsHeads == true ? "crown.fill" : "seal.fill"))
                        .font(.title)
                        .foregroundStyle(.white)
                    Text(coinIsHeads == nil ? "READY" : (coinIsHeads == true ? "HEADS" : "TAILS"))
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(.white)
                }
            }
            .padding(.top, 6)

            if flipCount > 0 {
                HStack(spacing: 16) {
                    Label("Heads: \(headsCount)", systemImage: "crown")
                        .font(.caption.bold())
                        .foregroundStyle(.orange)
                    Label("Tails: \(tailsCount)", systemImage: "seal")
                        .font(.caption.bold())
                        .foregroundStyle(.indigo)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color(.secondarySystemBackground), in: Capsule())
            }

            Button {
                let heads = Bool.random()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
                    coinIsHeads = heads
                    flipCount += 1
                    if heads { headsCount += 1 } else { tailsCount += 1 }
                }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                Label(flipCount == 0 ? "Flip Coin" : "Flip Again", systemImage: "arrow.triangle.2.circlepath")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    // MARK: - 4. Turn Countdown Timer

    private var timerTool: some View {
        let progress = timerDuration > 0 ? Double(remainingSeconds) / Double(timerDuration) : 0
        return VStack(spacing: 16) {
            HStack(spacing: 8) {
                ForEach(timerPresets, id: \.seconds) { preset in
                    let isSelected = timerDuration == preset.seconds
                    Button(preset.label) {
                        isTimerRunning = false
                        timerEndDate = nil
                        timerFinished = false
                        timerDuration = preset.seconds
                        remainingSeconds = preset.seconds
                    }
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(isSelected ? Color.accentColor : Color(.secondarySystemBackground), in: Capsule())
                    .foregroundStyle(isSelected ? .white : .primary)
                    .buttonStyle(.plain)
                }
            }

            ZStack {
                Circle()
                    .stroke(Color(.tertiarySystemFill), lineWidth: 10)
                    .frame(width: 140, height: 140)

                Circle()
                    .trim(from: 0, to: max(0, min(1, progress)))
                    .stroke(
                        timerFinished ? Color.red : (remainingSeconds <= 10 && isTimerRunning ? Color.orange : Color.accentColor),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 140, height: 140)
                    .animation(.linear(duration: 0.2), value: remainingSeconds)

                VStack(spacing: 2) {
                    Text(formatTimer(remainingSeconds))
                        .font(.system(size: 34, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(timerFinished ? .red : .primary)
                    if timerFinished {
                        Text("Time's up!")
                            .font(.caption.bold())
                            .foregroundStyle(.red)
                    }
                }
            }
            .padding(.vertical, 4)

            HStack(spacing: 12) {
                Button {
                    if isTimerRunning {
                        isTimerRunning = false
                        timerEndDate = nil
                    } else {
                        if remainingSeconds <= 0 {
                            remainingSeconds = timerDuration
                        }
                        timerFinished = false
                        timerEndDate = Date().addingTimeInterval(TimeInterval(remainingSeconds))
                        isTimerRunning = true
                    }
                } label: {
                    Label(isTimerRunning ? "Pause" : "Start", systemImage: isTimerRunning ? "pause.fill" : "play.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    isTimerRunning = false
                    timerEndDate = nil
                    timerFinished = false
                    remainingSeconds = timerDuration
                } label: {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                        .font(.headline)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func formatTimer(_ totalSeconds: Int) -> String {
        let mins = totalSeconds / 60
        let secs = totalSeconds % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
