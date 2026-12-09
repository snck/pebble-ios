import Foundation

struct EmojiSection: Identifiable, Equatable, Sendable {
    var id: String { title }
    let title: String
    let emojis: [String]
}

/// Curated spending-focused emoji catalog for category icons.
/// Every entry is a single grapheme cluster and all starter category emojis are included.
enum CategoryEmojiCatalog {
    static let sections: [EmojiSection] = [
        EmojiSection(
            title: "Food & drinks",
            emojis: ["🍜", "☕️", "🍽️", "🍔", "🍕", "🍣", "🍰", "🍺", "🛒", "🥗", "🧋", "🍎"]
        ),
        EmojiSection(
            title: "Transport & travel",
            emojis: ["🚌", "🚇", "🚕", "🚗", "⛽️", "🚲", "✈️", "🏨", "🚆", "🅿️"]
        ),
        EmojiSection(
            title: "Home & bills",
            emojis: ["🏠", "💡", "💧", "📶", "📱", "🛋️", "🧹", "🔧", "🧺", "🔑"]
        ),
        EmojiSection(
            title: "Shopping & lifestyle",
            emojis: ["🛍️", "👕", "👟", "💄", "🎁", "📦", "📚", "🪴", "💎", "🕶️"]
        ),
        EmojiSection(
            title: "Health & care",
            emojis: ["💊", "🏥", "🦷", "🏋️", "🧘", "💇", "🧴", "🩺"]
        ),
        EmojiSection(
            title: "Entertainment & hobbies",
            emojis: ["🎬", "🎮", "🎵", "🎟️", "📺", "🎨", "📷", "⚽️", "🎲", "🎧"]
        ),
        EmojiSection(
            title: "Pets, work & other",
            emojis: ["🐶", "🐱", "👶", "🎓", "💼", "💳", "🧾", "🏦", "🌿", "⭐️"]
        ),
    ]

    static var allEmojis: [String] {
        sections.flatMap(\.emojis)
    }
}
