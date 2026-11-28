import SwiftData
import SwiftUI
import TallyCore

struct TeamAppearancePickerSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Bindable var team: Team
    let allTeams: [Team]
    let fallbackIndex: Int

    @State private var name: String = ""
    @State private var selectedColorToken: String = ""
    @State private var selectedSymbol: String = ""
    @State private var customEmojiInput: String = ""
    @State private var saveErrorMessage: String?

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isDuplicateName: Bool {
        !trimmedName.isEmpty && allTeams.contains {
            $0.id != team.id && $0.name.caseInsensitiveCompare(trimmedName) == .orderedSame
        }
    }

    private var previewColor: Color {
        TallyItTeamColor.resolved(token: selectedColorToken, fallbackIndex: fallbackIndex).color
    }

    private var canSave: Bool {
        !trimmedName.isEmpty && !isDuplicateName
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        TeamBadgeIcon(
                            name: trimmedName.isEmpty ? team.name : trimmedName,
                            symbolName: selectedSymbol,
                            tint: previewColor,
                            size: 52,
                            cornerRadius: 14
                        )

                        VStack(alignment: .leading, spacing: 4) {
                            Text(trimmedName.isEmpty ? "Team Name" : trimmedName)
                                .font(.title3.bold())
                            Text(
                                selectedColorToken.isEmpty
                                    ? "Auto Color"
                                    : (TallyItTeamColor(rawValue: selectedColorToken)?.displayName ?? "Auto Color")
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)

                    TextField("Team Name", text: $name)
                        .submitLabel(.done)

                    if isDuplicateName {
                        Text("A team with this name already exists.")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                } header: {
                    Text("Identity")
                }

                Section("Team Color") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            Button {
                                selectedColorToken = ""
                            } label: {
                                VStack(spacing: 4) {
                                    ZStack {
                                        Circle()
                                            .fill(Color(.tertiarySystemFill))
                                            .frame(width: 34, height: 34)
                                        Image(systemName: "sparkles")
                                            .font(.caption.bold())
                                            .foregroundStyle(.primary)
                                        if selectedColorToken.isEmpty {
                                            Circle()
                                                .stroke(Color.primary, lineWidth: 2.5)
                                                .frame(width: 40, height: 40)
                                        }
                                    }
                                    Text("Auto")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)

                            ForEach(TallyItTeamColor.allCases) { swatch in
                                let isSelected = selectedColorToken == swatch.rawValue
                                Button {
                                    selectedColorToken = swatch.rawValue
                                } label: {
                                    VStack(spacing: 4) {
                                        ZStack {
                                            Circle()
                                                .fill(swatch.color)
                                                .frame(width: 34, height: 34)
                                            if isSelected {
                                                Image(systemName: "checkmark")
                                                    .font(.caption.bold())
                                                    .foregroundStyle(.white)
                                                Circle()
                                                    .stroke(swatch.color, lineWidth: 2.5)
                                                    .frame(width: 40, height: 40)
                                            }
                                        }
                                        Text(swatch.displayName)
                                            .font(.caption2)
                                            .foregroundStyle(isSelected ? .primary : .secondary)
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(swatch.displayName) color")
                                .accessibilityAddTraits(isSelected ? .isSelected : [])
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Badge Icon (Optional)") {
                    HStack {
                        TextField("Type any emoji from keyboard…", text: $customEmojiInput)
                            .onChange(of: customEmojiInput) { _, newValue in
                                if let extracted = TallyItIconCatalog.extractFirstEmoji(from: newValue) {
                                    selectedSymbol = extracted
                                    customEmojiInput = extracted
                                }
                            }

                        if !selectedSymbol.isEmpty {
                            Button("Clear") {
                                selectedSymbol = ""
                                customEmojiInput = ""
                            }
                            .font(.caption.bold())
                            .buttonStyle(.bordered)
                        }
                    }

                    ForEach(TallyItIconCatalog.categories) { category in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(category.title)
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)

                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                                ForEach(category.emojis, id: \.self) { emoji in
                                    let isSelected = selectedSymbol == emoji
                                    Button {
                                        selectedSymbol = emoji
                                        customEmojiInput = emoji
                                    } label: {
                                        Text(emoji)
                                            .font(.title3)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 38)
                                            .background(
                                                isSelected ? previewColor.opacity(0.22) : Color(.tertiarySystemFill),
                                                in: RoundedRectangle(cornerRadius: 10)
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10)
                                                    .stroke(isSelected ? previewColor : Color.clear, lineWidth: 2)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Edit Team")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                name = team.name
                selectedColorToken = team.colorToken
                selectedSymbol = team.symbolName
                customEmojiInput = TallyItIconCatalog.isEmoji(team.symbolName) ? team.symbolName : ""
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveChanges()
                    }
                    .disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { TallyKeyboard.dismiss() }
                }
            }
            .alert(
                "Could Not Save",
                isPresented: Binding(
                    get: { saveErrorMessage != nil },
                    set: { if !$0 { saveErrorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) { saveErrorMessage = nil }
            } message: {
                Text(saveErrorMessage ?? "")
            }
        }
    }

    private func saveChanges() {
        guard canSave else { return }

        team.name = trimmedName
        team.colorToken = selectedColorToken
        team.symbolName = selectedSymbol

        let targetTeamID = team.id
        let descriptor = FetchDescriptor<MatchScoreEntry>(
            predicate: #Predicate { $0.teamID == targetTeamID }
        )
        var affectedMatchIDs: Set<UUID> = []
        if let entries = try? context.fetch(descriptor) {
            for entry in entries {
                entry.teamName = trimmedName
                entry.colorToken = selectedColorToken
                entry.symbolName = selectedSymbol
                if let match = entry.match {
                    affectedMatchIDs.insert(match.id)
                }
            }
        }

        if let error = context.saveReportingError() {
            saveErrorMessage = error
            return
        }

        TallyItWidgetStore.reloadControls()
        #if canImport(ActivityKit)
        if !affectedMatchIDs.isEmpty {
            let matchDescriptor = FetchDescriptor<Match>()
            if let allMatches = try? context.fetch(matchDescriptor) {
                let matchesToRefresh = allMatches.filter { affectedMatchIDs.contains($0.id) }
                Task {
                    for match in matchesToRefresh {
                        await LiveActivityManager.shared.updateIfActive(for: match)
                    }
                }
            }
        }
        #endif

        dismiss()
    }
}
