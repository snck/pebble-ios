import SwiftUI
import UIKit

/// Calm, neutral palette matching Pebble's web design tokens.
/// Deliberately no red or warning colors anywhere in the app.
enum Theme {
    static let bg = Color.adaptive(light: 0xF6F4EF, dark: 0x161513)
    static let surface = Color.adaptive(light: 0xFFFFFF, dark: 0x211F1C)
    static let text = Color.adaptive(light: 0x23211D, dark: 0xECE8E0)
    static let muted = Color.adaptive(light: 0x77726A, dark: 0x9C968C)
    static let line = Color.adaptive(light: 0xE7E3DA, dark: 0x2F2D29)
    static let chip = Color.adaptive(light: 0xEFECE5, dark: 0x2B2925)
    static let accent = Color.adaptive(light: 0x3F7D6E, dark: 0x7CC0AD)
    static let accentContrast = Color.adaptive(light: 0xFFFFFF, dark: 0x10201B)
    static let positiveBadge = Color.adaptive(
        light: 0xDCE7E2, // ~14% accent (#3f7d6e) mixed into bg (#f6f4ef)
        dark: 0x242D2A   // ~14% accent (#7cc0ad) mixed into bg (#161513)
    )
    static let shadow = Color.adaptive(
        light: UIColor(red: 35 / 255, green: 33 / 255, blue: 29 / 255, alpha: 0.14),
        dark: UIColor(red: 0, green: 0, blue: 0, alpha: 0.50)
    )

    static let cardRadius: CGFloat = 14
    static let inputRadius: CGFloat = 10
    static let buttonRadius: CGFloat = 12
    static let maxContentWidth: CGFloat = 560
}

private extension Color {
    static func adaptive(light lightHex: UInt32, dark darkHex: UInt32) -> Color {
        adaptive(light: UIColor(hex: lightHex), dark: UIColor(hex: darkHex))
    }

    static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
}

private extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255
        let g = CGFloat((hex >> 8) & 0xFF) / 255
        let b = CGFloat(hex & 0xFF) / 255
        self.init(red: r, green: g, blue: b, alpha: alpha)
    }
}
