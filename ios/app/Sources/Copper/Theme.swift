import SwiftUI

/// One Omarchy theme's colours by role (Themes.swift, from android/themes).
struct Palette: Sendable {
    let name: String
    let dark: Bool
    let background, darkBackground, darkerBackground, lighterBackground: UInt32
    let foreground, brightForeground, darkForeground, accent, red: UInt32

    static let fallback = "tokyo-night"
    static func named(_ n: String) -> Palette? { all.first { $0.name == n } }
}

/// The colours in use, with the roles Android uses (android/tools/brand.py): flat fills,
/// hairlines, the accent for state and the main action, your bubbles a little accent,
/// theirs the panel's fill. The palette is the theme chosen in Settings, or the one your
/// desktop Copper sends (Model.applyTheme); views are drawn again when it changes.
enum Theme {
    nonisolated(unsafe) static var palette = Palette.named(Palette.fallback)!

    static var background: Color { color(palette.background) }
    /// Lists and their rows (the desktop's dark_background).
    static var panel: Color { color(palette.darkBackground) }
    /// The bar along the bottom (darker_background).
    static var bar: Color { color(palette.darkerBackground) }
    static var raised: Color { color(palette.lighterBackground) }
    static var foreground: Color { color(palette.foreground) }
    static var bright: Color { color(palette.brightForeground) }
    static var quiet: Color { color(palette.darkForeground) }
    static var accent: Color { color(palette.accent) }
    static var red: Color { color(palette.red) }
    /// Where two areas of one fill meet.
    static var hair: Color { color(mix(palette.background, palette.foreground, 0.07)) }
    /// Your messages: the desktop's `sent`.
    static var mine: Color { color(mix(palette.darkBackground, palette.accent, 0.10)) }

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
