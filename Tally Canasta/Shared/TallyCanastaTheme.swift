import SwiftUI

// MARK: - Team Color Palette (Matches Tally: Count & Tally: It Suite Palette)

nonisolated enum TallyCanastaTeamColor: String, CaseIterable, Identifiable, Sendable {
    case blue
    case red
    case green
    case orange
    case purple
    case teal
    case indigo

    var id: String { rawValue }

    var displayName: String {
        rawValue.capitalized
    }

    var color: Color {
        switch self {
        case .blue: return .blue
        case .red: return .red
        case .green: return .green
        case .orange: return .orange
        case .purple: return .purple
        case .teal: return .teal
        case .indigo: return .indigo
        }
    }

    /// Resolves a stored color token, or falls back deterministically by team index (0=blue, 1=red, 2=green).
    static func resolved(token: String, fallbackIndex: Int) -> TallyCanastaTeamColor {
        if let exact = TallyCanastaTeamColor(rawValue: token) {
            return exact
        }
        let palette = Self.allCases
        let safeIdx = abs(fallbackIndex) % palette.count
        return palette[safeIdx]
    }
}

// MARK: - Team Emoji & Symbol Catalog

struct TallyCanastaIconCategory: Identifiable, Sendable {
    let id: String
    let title: String
    let emojis: [String]
}

nonisolated enum TallyCanastaIconCatalog: Sendable {
    static let quickEmojis: [String] = [
        "♠️", "♥️", "♦️", "♣️", "🃏", "👑", "🔥", "⭐"
    ]

    static let categories: [TallyCanastaIconCategory] = [
        TallyCanastaIconCategory(
            id: "cards",
            title: "Cards & Table",
            emojis: ["♠️", "♥️", "♦️", "♣️", "🃏", "🎴", "🏆", "👑", "🎲", "🎯", "💎", "🍀"]
        ),
        TallyCanastaIconCategory(
            id: "mascots",
            title: "Teams & Mascots",
            emojis: ["🦁", "🦅", "🐺", "🦊", "🦈", "🐻", "🐯", "🐉", "🐝", "🦉", "🦄", "🐙"]
        ),
        TallyCanastaIconCategory(
            id: "vibes",
            title: "Energy & Icons",
            emojis: ["🔥", "⚡", "⭐", "🎉", "🚀", "💥", "🛡️", "⚔️", "🌟", "☀️", "🌙", "❤️"]
        )
    ]

    static func isEmoji(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        return trimmed.unicodeScalars.contains { !$0.isASCII }
    }

    static func extractFirstEmoji(from text: String) -> String? {
        for character in text {
            let hasEmojiScalar = character.unicodeScalars.contains { scalar in
                scalar.properties.isEmojiPresentation
                    || (scalar.properties.isEmoji && !scalar.isASCII)
            }
            if hasEmojiScalar {
                return String(character)
            }
        }
        return nil
    }

    static func monogram(for name: String) -> String {
        let words = name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace })
        if words.count >= 2, let first = words[0].first, let second = words[1].first {
            return String([first, second]).uppercased()
        }
        if let first = words.first {
            return String(first.prefix(2)).uppercased()
        }
        return "?"
    }
}

// MARK: - Reusable Team Badge View

struct TeamBadgeIcon: View {
    let name: String
    let symbolName: String
    let tint: Color
    var size: CGFloat = 32
    var cornerRadius: CGFloat = 8

    var body: some View {
        let trimmedIcon = symbolName.trimmingCharacters(in: .whitespacesAndNewlines)
        Group {
            if !trimmedIcon.isEmpty {
                if TallyCanastaIconCatalog.isEmoji(trimmedIcon) {
                    Text(trimmedIcon)
                        .font(.system(size: size * 0.56))
                        .minimumScaleFactor(0.5)
                } else {
                    Image(systemName: trimmedIcon)
                        .font(.system(size: size * 0.46, weight: .semibold))
                        .foregroundStyle(tint)
                }
            } else {
                Text(TallyCanastaIconCatalog.monogram(for: name))
                    .font(.system(size: size * 0.40, weight: .heavy, design: .rounded))
                    .foregroundStyle(tint)
                    .minimumScaleFactor(0.5)
            }
        }
        .frame(width: size, height: size)
        .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: cornerRadius))
        .accessibilityHidden(true)
    }
}
