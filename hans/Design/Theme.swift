import SwiftUI

/// Muted blue on cool neutrals, replacing the sage in handoff_ui.md section 2.3.
/// The blue is darker in light mode and lighter in dark mode so text stays readable.
enum Theme {
    static let background = adaptive(light: 0xF4F5F7, dark: 0x22252A)
    static let surface = adaptive(light: 0xFFFFFF, dark: 0x2E3238)
    static let border = adaptive(light: 0xDFE2E7, dark: 0x3E434B)
    static let accent = adaptive(light: 0x4A6F94, dark: 0x9DBEDC)

    // How spending compares with its budget. The backup status and the renewal
    // countdown use the green and the bright red too.
    static let onTrack = adaptive(light: 0x2E7D4F, dark: 0x7CCB95)
    static let ahead = adaptive(light: 0xA17A00, dark: 0xF2D05C)
    static let over = adaptive(light: 0xCF5A00, dark: 0xFF9F45)
    static let farOver = adaptive(light: 0xE5201B, dark: 0xFF5449)
    static let doubleOver = adaptive(light: 0x8A1414, dark: 0xC94040)

    static let cornerRadius: CGFloat = 16

    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
