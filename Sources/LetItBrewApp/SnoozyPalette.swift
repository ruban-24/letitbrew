import AppKit
import LetItBrewAppCore
import SwiftUI

enum SnoozyColors {
    static let navy = dynamic(light: 0x1F2A66, dark: 0x7383E0)
    static let ink = Color(nsColor: inkNSColor)
    static let inkNSColor = dynamicNSColor(light: 0x1B2350, dark: 0xF3F1FF)
    static let secondaryText = dynamic(light: 0x535B86, dark: 0xB7BCE0)
    static let moon = dynamic(light: 0xF6D36B, dark: 0xF6D36B)
    static let orange = Color(nsColor: orangeNSColor)
    static let orangeNSColor = dynamicNSColor(light: 0xF2711C, dark: 0xF2711C)

    static let button = dynamic(light: 0x1F2A66, dark: 0xF6D36B)
    static let buttonInk = dynamic(light: 0xFFFFFF, dark: 0x1B2350)
    static let card = dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.75, darkAlpha: 0.07)
    static let line = dynamic(light: 0x1B2350, dark: 0xFFFFFF, lightAlpha: 0.12, darkAlpha: 0.12)

    static let skyTop = dynamic(light: 0xE9ECFF, dark: 0x0F1535)
    static let skyMiddle = dynamic(light: 0xF7F4FF, dark: 0x18204A)
    static let skyBottom = dynamic(light: 0xFFFAF0, dark: 0x241F45)
    static let glowTop = dynamic(light: 0xF4F5FA, dark: 0x161B3A)
    static let glowBottom = dynamic(light: 0xECEEF6, dark: 0x0F1330)

    static let tile = dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.6, darkAlpha: 0.05)
    static let tileSelected = dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, darkAlpha: 0.1)
    static let settingsTileSelected = dynamic(light: 0xF4F5FC, dark: 0xFFFFFF, darkAlpha: 0.1)
    static let tileBorder = dynamic(light: 0x1B2350, dark: 0xFFFFFF, lightAlpha: 0.12, darkAlpha: 0.14)
    static let logoChip = dynamic(light: 0xEEF0F7, dark: 0xFFFFFF, darkAlpha: 0.1)
    static let placementStripStart = dynamic(light: 0xBFD9F2, dark: 0x1B2140)
    static let placementStripEnd = dynamic(light: 0xE7D9F3, dark: 0x2A2350)

    static let menuHeaderTop = dynamic(light: 0xEEF1FB, dark: 0x252A48)
    static let menuHeaderBottom = dynamic(light: 0xF8F8FB, dark: 0x1E2036)
    static let settingsHeaderTop = dynamic(light: 0xEDEFF8, dark: 0x24263A)
    static let settingsHeaderBottom = dynamic(light: 0xF4F4F8, dark: 0x1F2030)
    static let settingsBackground = dynamic(light: 0xF7F7FA, dark: 0x1C1C22)

    static let notchBlack = Color.black
    static let notchRow = Color.white.opacity(0.07)

    static func dynamic(
        light: UInt32,
        dark: UInt32,
        lightAlpha: CGFloat = 1,
        darkAlpha: CGFloat = 1
    ) -> Color {
        Color(nsColor: dynamicNSColor(
            light: light,
            dark: dark,
            lightAlpha: lightAlpha,
            darkAlpha: darkAlpha
        ))
    }

    static func dynamicNSColor(
        light: UInt32,
        dark: UInt32,
        lightAlpha: CGFloat = 1,
        darkAlpha: CGFloat = 1
    ) -> NSColor {
        NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let channels = SnoozyHex.channels(Int(isDark ? dark : light))
            return NSColor(
                srgbRed: channels.red,
                green: channels.green,
                blue: channels.blue,
                alpha: isDark ? darkAlpha : lightAlpha
            )
        }
    }
}
