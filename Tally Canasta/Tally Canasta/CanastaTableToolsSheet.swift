import SwiftUI
import TallyCore
import UIKit

enum CanastaToolTab: String, CaseIterable, Identifiable {
    case meldCalc = "Meld Calc"
    case dealer = "First Dealer"
    case cheatSheet = "Card Values"

    var id: String { rawValue }
}

struct CanastaTableToolsSheet: View {
    @Environment(\.dismiss) private var dismiss

    let game: CanastaGame
    var onSetDealer: (CanastaTeamSlot) -> Void

    @State private var selectedTab: CanastaToolTab = .meldCalc

    // Opening Meld Calculator counts
    @State private var jokers = 0
    @State private var deuces = 0
    @State private var aces = 0
    @State private var highCards = 0
    @State private var lowCards = 0
    @State private var black3s = 0

    // Random First Dealer
    @State private var pickedSlot: CanastaTeamSlot?

    private var meldTotal: Int {
        TallyMath.sum([
            TallyMath.multiply(jokers, game.jokerPts),
            TallyMath.multiply(deuces, game.deucePts),
            TallyMath.multiply(aces, game.acePts),
            TallyMath.multiply(highCards, game.highCardPts),
            TallyMath.multiply(lowCards, game.lowCardPts),
            TallyMath.multiply(black3s, game.black3Pts)
        ])
    }

    private var totalCardCount: Int {
        jokers + deuces + aces + highCards + lowCards + black3s
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Picker("Tool", selection: $selectedTab) {
                    ForEach(CanastaToolTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                ScrollView {
                    VStack(spacing: 16) {
                        switch selectedTab {
                        case .meldCalc:
                            meldCalculatorView
                        case .dealer:
                            firstDealerView
                        case .cheatSheet:
                            cardValuesCheatSheet
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }
            }
            .padding(.top, 8)
            .navigationTitle("Table Tools")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - 1. Opening Meld Calculator

    private var meldCalculatorView: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("HAND MELD TOTAL")
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(.secondary)
                        Text("\(meldTotal) pts")
                            .font(.system(size: 34, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    }
                    Spacer()
                    if totalCardCount > 0 {
                        Button("Reset") {
                            withAnimation {
                                jokers = 0
                                deuces = 0
                                aces = 0
                                highCards = 0
                                lowCards = 0
                                black3s = 0
                            }
                        }
                        .font(.caption.bold())
                        .buttonStyle(.bordered)
                    }
                }

                Divider()

                // Live readiness check against each team's required opening meld
                HStack(spacing: 8) {
                    ForEach(game.activeTeamSlots) { slot in
                        let name = game.teamName(for: slot)
                        let req = game.openingMeld(for: game.teamTotal(for: slot))
                        let meetsReq = meldTotal >= req
                        let remaining = max(0, req - meldTotal)
                        let teamColor = game.teamColor(for: slot).color

                        VStack(spacing: 3) {
                            Text(name)
                                .font(.caption2.bold())
                                .lineLimit(1)
                            Text("Req \(req)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                            Label(
                                meetsReq ? "Ready!" : "-\(remaining)",
                                systemImage: meetsReq ? "checkmark.circle.fill" : "circle.dashed"
                            )
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(meetsReq ? .green : teamColor)
                            .monospacedDigit()
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 4)
                        .background(
                            (meetsReq ? Color.green : teamColor).opacity(0.12),
                            in: RoundedRectangle(cornerRadius: 10)
                        )
                    }
                }
            }
            .padding()
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))

            VStack(spacing: 8) {
                meldCardRow(title: "Jokers", points: game.jokerPts, count: $jokers)
                meldCardRow(title: "Deuces (2s)", points: game.deucePts, count: $deuces)
                meldCardRow(title: "Aces", points: game.acePts, count: $aces)
                meldCardRow(title: "8 through King", points: game.highCardPts, count: $highCards)
                meldCardRow(title: "4 through 7", points: game.lowCardPts, count: $lowCards)
                meldCardRow(title: "Black 3s", points: game.black3Pts, count: $black3s)
            }
            .padding()
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private func meldCardRow(title: String, points: Int, count: Binding<Int>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text("+\(points) pts each")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Spacer()

            HStack(spacing: 10) {
                Button {
                    if count.wrappedValue > 0 {
                        count.wrappedValue -= 1
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(count.wrappedValue > 0 ? Color.secondary : Color.secondary.opacity(0.3))
                }
                .buttonStyle(.plain)
                .disabled(count.wrappedValue == 0)

                Text("\(count.wrappedValue)")
                    .font(.headline.monospacedDigit())
                    .frame(minWidth: 26)

                Button {
                    count.wrappedValue += 1
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.tint)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 2)
    }

    // MARK: - 2. Random First Dealer

    private var firstDealerView: some View {
        VStack(spacing: 16) {
            if let slot = pickedSlot {
                let name = game.teamName(for: slot)
                let color = game.teamColor(for: slot).color
                let alreadyDealer = game.currentDealerSlot == slot

                VStack(spacing: 10) {
                    TeamBadgeIcon(
                        name: name,
                        symbolName: game.teamSymbol(for: slot),
                        tint: color,
                        size: 56,
                        cornerRadius: 16
                    )
                    Text(name)
                        .font(.title2.bold())
                    Text("Deals first!")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if game.winner == nil {
                        Button {
                            onSetDealer(slot)
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        } label: {
                            Label(
                                alreadyDealer ? "Current Dealer" : "Set as Current Dealer",
                                systemImage: alreadyDealer ? "checkmark.circle.fill" : "person.crop.circle.badge.checkmark"
                            )
                            .font(.subheadline.bold())
                        }
                        .buttonStyle(.bordered)
                        .tint(color)
                        .disabled(alreadyDealer)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(color.opacity(0.4), lineWidth: 1.5)
                )
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "suit.spade.fill")
                        .font(.largeTitle)
                        .foregroundStyle(.tint)
                    Text("Pick Random First Dealer")
                        .font(.headline)
                    Text("Fairly select which team deals first from this game's \(game.activeTeamSlots.count) teams.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
            }

            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                    pickedSlot = game.activeTeamSlots.randomElement()
                }
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            } label: {
                Label(
                    pickedSlot == nil ? "Pick Random Team" : "Pick Again",
                    systemImage: "shuffle"
                )
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    // MARK: - 3. Live Game Card Values Cheat Sheet

    private var cardValuesCheatSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            cheatSection("Bonuses & Canastas") {
                cheatRow("Winning Score", value: "\(game.targetScore)")
                cheatRow("Pure Canasta", value: "+\(game.purePts)")
                cheatRow("Mixed Canasta", value: "+\(game.mixedPts)")
                if game.wildCanastaPts > 0 {
                    cheatRow("Wild Canasta", value: "+\(game.wildCanastaPts)")
                }
                cheatRow("Red 3 (2x at ±4+)", value: "±\(game.red3Pts)")
                cheatRow("Going Out", value: "+\(game.outPts)")
                cheatRow("Going Out Concealed", value: "+\(game.outConcealedPts)")
            }

            cheatSection("Card Point Values") {
                cheatRow("Jokers", value: "\(game.jokerPts) pts")
                cheatRow("Deuces (2s)", value: "\(game.deucePts) pts")
                cheatRow("Aces", value: "\(game.acePts) pts")
                cheatRow("8 through King", value: "\(game.highCardPts) pts")
                cheatRow("4 through 7", value: "\(game.lowCardPts) pts")
                cheatRow("Black 3s", value: "\(game.black3Pts) pts")
            }

            cheatSection("Opening Meld Tiers") {
                cheatRow("Below 0", value: "\(game.meldBelowZero) pts")
                cheatRow("0 to \(max(0, game.meldTier1Threshold - 1))", value: "\(game.meldTier1Requirement) pts")
                cheatRow("\(game.meldTier1Threshold) to \(max(game.meldTier1Threshold, game.meldTier2Threshold - 1))", value: "\(game.meldTier2Requirement) pts")
                cheatRow("\(game.meldTier2Threshold)+", value: "\(game.meldTier3Requirement) pts")
            }
        }
    }

    private func cheatSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.heavy))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            VStack(spacing: 6) {
                content()
            }
            .padding()
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private func cheatRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
            Spacer()
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(.tint)
        }
    }
}
