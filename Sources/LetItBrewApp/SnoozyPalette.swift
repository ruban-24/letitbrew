import AppKit
import LetItBrewAppCore
import SwiftUI

enum SnoozyColors {
    static let window = dynamic(light: 0xF5F7FA, dark: 0x191C23)
    static let card = dynamic(light: 0xFFFFFF, dark: 0x262A33)
    static let inset = dynamic(light: 0xF6F8FC, dark: 0x20252E)

    static let ink = Color(nsColor: inkNSColor)
    static let inkNSColor = dynamicNSColor(light: 0x1B2350, dark: 0xF4F7FF)
    static let secondaryText = dynamic(light: 0x535B86, dark: 0xB7BCE0)
    static let tertiaryText = dynamic(light: 0x5C6585, dark: 0xA9AECB)

    static let navy = dynamic(light: 0x1F2A66, dark: 0x1F2A66)
    static let accent = dynamic(light: 0x1F2A66, dark: 0x7383E0)
    static let moon = dynamic(light: 0xF6D36B, dark: 0xF6D36B)
    static let button = dynamic(light: 0x1F2A66, dark: 0xF6D36B)
    static let buttonInk = dynamic(light: 0xFFFFFF, dark: 0x1B2350)
    static let neutralButton = dynamic(light: 0xEBEFF7, dark: 0x373E4B)

    static let edge = dynamic(light: 0x1B2350, dark: 0xFFFFFF, lightAlpha: 0x21 / 255, darkAlpha: 0x21 / 255)
    static let divider = dynamic(light: 0x1B2350, dark: 0xFFFFFF, lightAlpha: 0x16 / 255, darkAlpha: 0x18 / 255)
    static let cardShadow = dynamic(light: 0x121D46, dark: 0x000000, lightAlpha: 0x09 / 255, darkAlpha: 0x16 / 255)

    static let connected = dynamic(light: 0x2FB35A, dark: 0x59D583)
    static let connectedText = dynamic(light: 0x22783F, dark: 0x78DB98)
    static let orange = Color(nsColor: orangeNSColor)
    static let orangeNSColor = dynamicNSColor(light: 0xF2711C, dark: 0xF2711C)
    static let needsYouText = dynamic(light: 0xA84B0C, dark: 0xFFB57C)
    static let destructive = dynamic(light: 0xD93B30, dark: 0xD93B30)
    static let destructiveText = dynamic(light: 0xB92F28, dark: 0xFF8D82)

    static let switchOff = dynamic(light: 0xCBD0DC, dark: 0x555D6B)
    static let switchDisabled = dynamic(light: 0xD5D9E2, dark: 0x474C56)
    static let switchDisabledKnob = dynamic(light: 0xF2F3F6, dark: 0x9BA1AB)
    static let buttonShadow = dynamic(light: 0x17214C, dark: 0x17214C, lightAlpha: 0x18 / 255, darkAlpha: 0x18 / 255)
    static let welcomeButtonShadow = dynamic(light: 0x101942, dark: 0x101942, lightAlpha: 0x24 / 255, darkAlpha: 0x24 / 255)

    static let logoWell = dynamic(light: 0xEEF0F7, dark: 0xEEF0F7)
    static let logoWellEdge = dynamic(light: 0x162554, dark: 0x162554, lightAlpha: 0x0C / 255, darkAlpha: 0x0C / 255)
    static let logoFallback = dynamic(light: 0x535B86, dark: 0x535B86)
    static let piWell = dynamic(light: 0x1B2350, dark: 0x1B2350)
    static let piWellEdge = dynamic(light: 0xB7BCE0, dark: 0xB7BCE0, lightAlpha: 0x4D / 255, darkAlpha: 0x4D / 255)

    static let shelf = dynamic(light: 0xFFFFFF, dark: 0x142344, lightAlpha: 0xED / 255, darkAlpha: 0xF5 / 255)
    static let shelfEdge = dynamic(light: 0x1B2350, dark: 0xFFFFFF, lightAlpha: 0x1C / 255, darkAlpha: 0x26 / 255)
    static let shelfShadow = dynamic(light: 0x162250, dark: 0x162250, lightAlpha: 0x0B / 255, darkAlpha: 0x0B / 255)
    static let shelfWellEdge = dynamic(light: 0x15264F, dark: 0x15264F, lightAlpha: 0x26 / 255, darkAlpha: 0x26 / 255)
    static let shelfWellShadow = dynamic(light: 0x0C1B3D, dark: 0x0C1B3D, lightAlpha: 0x1C / 255, darkAlpha: 0x1C / 255)
    static let shelfRing = dynamic(light: 0x536793, dark: 0xA5B2D2)
    static let hintShadow = dynamic(light: 0x070F38, dark: 0x070F38, lightAlpha: 0x2D / 255, darkAlpha: 0x2D / 255)

    static let skyTop = dynamic(light: 0xE9ECFF, dark: 0x0F1535)
    static let skyMiddle = dynamic(light: 0xF7F4FF, dark: 0x18204A)
    static let skyBottom = dynamic(light: 0xFFFAF0, dark: 0x241F45)
    static let glowTop = dynamic(light: 0xF4F5FA, dark: 0x161B3A)
    static let glowBottom = dynamic(light: 0xECEEF6, dark: 0x0F1330)

    static let tile = dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.6, darkAlpha: 0.05)
    static let tileSelected = dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, darkAlpha: 0.1)
    static let settingsTileSelected = dynamic(light: 0xF4F5FC, dark: 0xFFFFFF, darkAlpha: 0.1)
    static let placementStripStart = dynamic(light: 0xBFD9F2, dark: 0x1B2140)
    static let placementStripEnd = dynamic(light: 0xE7D9F3, dark: 0x2A2350)

    static let menuHeaderTop = dynamic(light: 0xEEF1FB, dark: 0x252A48)
    static let menuHeaderBottom = dynamic(light: 0xF8F8FB, dark: 0x1E2036)
    static let settingsHeaderTop = dynamic(light: 0xEDEFF8, dark: 0x24263A)
    static let settingsHeaderBottom = dynamic(light: 0xF4F4F8, dark: 0x1F2030)

    static let notchBlack = Color.black
    static let notchButton = Color.white.opacity(0.1)
    static let notchKnob = dynamic(light: 0x0A1021, dark: 0x0A1021)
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
