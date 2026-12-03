import SwiftUI

/// The desktop's colours (crates/joma-theme: Tokyo Night, Omarchy's default) with the
/// roles Android uses (android/tools/brand.py): flat fills, hairlines, the accent for
/// state and the main action, your bubbles a little accent, theirs the panel's fill.
/// Following the desktop's Omarchy theme comes later (Android's JomaPalette).
enum Theme {
    static let backgroundRGB: UInt32 = 0x1a1b26
    static let panelRGB: UInt32 = 0x13141c
    static let foregroundRGB: UInt32 = 0xa9b1d6
    static let accentRGB: UInt32 = 0x7aa2f7

    static let background = color(backgroundRGB)
    /// Lists and their rows (the desktop's dark_background).
    static let panel = color(panelRGB)
    /// The bar along the bottom (darker_background).
    static let bar = color(0x0e0e14)
    static let raised = color(0x24283b)
    static let foreground = color(foregroundRGB)
    static let bright = color(0xc0caf5)
    static let quiet = color(0x565f89)
    static let accent = color(accentRGB)
    static let red = color(0xf7768e)
    /// Where two areas of one fill meet.
    static let hair = color(mix(backgroundRGB, foregroundRGB, 0.07))
    /// Your messages: the desktop's `sent`.
    static let mine = color(mix(panelRGB, accentRGB, 0.10))

    static func color(_ rgb: UInt32) -> Color {
        Color(red: Double((rgb >> 16) & 0xff) / 255, green: Double((rgb >> 8) & 0xff) / 255,
              blue: Double(rgb & 0xff) / 255)
    }

    static func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        func ch(_ s: UInt32) -> UInt32 {
            let x = Double((a >> s) & 0xff), y = Double((b >> s) & 0xff)
            return UInt32((x + (y - x) * t).rounded()) << s
        }
        return ch(16) | ch(8) | ch(0)
    }
}

/// The desktop's times: 24-hour today, the date before.
func shortTime(_ d: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_GB")
    f.dateFormat = Calendar.current.isDateInToday(d) ? "HH:mm" : "d MMM"
    return f.string(from: d)
}
