import AppKit
import SwiftUI

enum SettingsStyle {
    static let width: CGFloat = 660
    static let toolbarHeight: CGFloat = 90
    static let maximumPaneHeight: CGFloat = 669

    static let toolbarTop = SnoozyColors.dynamic(light: 0xE9EFF9, dark: 0x202A3B)
    static let toolbarBottom = SnoozyColors.dynamic(light: 0xF5F7FA, dark: 0x1C212C)
    static let selectedTabRim = SnoozyColors.dynamic(light: 0x7383E0, dark: 0x7383E0, lightAlpha: 0)
    static let selectedTabHighlight = SnoozyColors.dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0x20 / 255, darkAlpha: 0)
    static let selectedTabShadow = SnoozyColors.dynamic(light: 0x131E46, dark: 0x000000, lightAlpha: 0x24 / 255, darkAlpha: 0x22 / 255)
    static let warning = SnoozyColors.dynamic(light: 0x794606, dark: 0xFFDC8B)
    static let waitingRim = fixed(0xAF8613, alpha: 0x4D / 255)
    static let inactive = fixed(0x8993A8)

    static func fixed(_ hex: UInt32, alpha: CGFloat = 1) -> Color {
        SnoozyColors.dynamic(light: hex, dark: hex, lightAlpha: alpha, darkAlpha: alpha)
    }
}

struct SettingsTabBar: View {
    @Binding var selection: SettingsPane

    var body: some View {
        VStack(spacing: 6) {
            Text(selection.title)
                .settingsType(13, .semibold, lineSpacing: 2)
                .foregroundStyle(SnoozyColors.ink)
                .accessibilityHidden(true)
            HStack(spacing: 4) {
                ForEach(SettingsPane.allCases) { pane in
                    tab(pane)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Settings sections")
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity)
        .frame(height: SettingsStyle.toolbarHeight, alignment: .top)
        .background(LinearGradient(
            colors: [SettingsStyle.toolbarTop, SettingsStyle.toolbarBottom],
            startPoint: .top,
            endPoint: .bottom
        ))
        .overlay(alignment: .bottom) {
            SnoozyColors.edge.frame(height: 0.5)
        }
    }

    private func tab(_ pane: SettingsPane) -> some View {
        let isSelected = pane == selection
        return Button {
            selection = pane
        } label: {
            VStack(spacing: 3) {
                Image(systemName: pane.systemImage)
                    .symbolRenderingMode(.monochrome)
                    .font(.system(size: 16, weight: .medium))
                    .frame(height: 18)
                Text(pane.title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
            }
        }
        .buttonStyle(SettingsTabStyle(isSelected: isSelected))
        .focusEffectDisabled()
        .accessibilityLabel(pane.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("settings-tab-\(pane.id)")
    }
}

private struct SettingsTabStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        configuration.label
            .frame(width: 74, height: 48)
            .foregroundStyle(isSelected ? .white : SnoozyColors.tertiaryText)
            .background {
                if isSelected {
                    shape
                        .fill(SnoozyColors.navy)
                        .shadow(color: SettingsStyle.selectedTabShadow, radius: 2, y: 2)
                        .overlay(shape.strokeBorder(
                            LinearGradient(
                                colors: [SettingsStyle.selectedTabHighlight, .clear],
                                startPoint: .top,
                                endPoint: .center
                            ),
                            lineWidth: 1
                        ))
                        .overlay(shape.strokeBorder(SettingsStyle.selectedTabRim, lineWidth: 1))
                }
            }
            .opacity(configuration.isPressed ? 0.75 : 1)
            .modifier(SnoozyFocusRing(shape: shape))
            .contentShape(shape)
    }
}

struct SettingsWindowChrome: NSViewRepresentable {
    let title: String

    func makeNSView(context: Context) -> ChromeView {
        ChromeView()
    }

    func updateNSView(_ view: ChromeView, context: Context) {
        view.title = title
    }

    final class ChromeView: NSView {
        var title = "" {
            didSet { apply() }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            apply()
        }

        private func apply() {
            guard let window else { return }
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.titlebarSeparatorStyle = .none
            window.styleMask.insert(.fullSizeContentView)
            if window.title != title { window.title = title }
        }
    }
}

struct SettingsGroup<Content: View>: View {
    var title: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title)
                    .settingsType(14, .semibold)
                    .tracking(-0.15)
                    .foregroundStyle(SnoozyColors.ink)
                    .padding(.leading, 2)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .settingsCard()
        }
    }
}

private struct SettingsRowInsetKey: EnvironmentKey {
    static let defaultValue: CGFloat = 12
}

extension EnvironmentValues {
    var settingsRowInset: CGFloat {
        get { self[SettingsRowInsetKey.self] }
        set { self[SettingsRowInsetKey.self] = newValue }
    }
}

private struct SettingsRowPadding: ViewModifier {
    @Environment(\.settingsRowInset) private var inset

    func body(content: Content) -> some View {
        content
            .frame(minHeight: 26)
            .padding(.horizontal, 16)
            .padding(.vertical, inset)
    }
}

extension View {
    func settingsType(_ size: CGFloat, _ weight: Font.Weight = .regular, lineSpacing: CGFloat = 1) -> some View {
        font(.system(size: size, weight: weight))
            .lineSpacing(lineSpacing)
            .padding(.vertical, lineSpacing / 2)
    }

    func settingsCard() -> some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        return background(shape.fill(SnoozyColors.card).shadow(color: SnoozyColors.cardShadow, radius: 1, y: 1))
            .overlay(shape.strokeBorder(SnoozyColors.edge, lineWidth: 0.5).allowsHitTesting(false))
    }

    func settingsRowPadding() -> some View {
        modifier(SettingsRowPadding())
    }
}

struct SettingsRowDivider: View {
    var body: some View {
        SnoozyColors.divider
            .frame(height: 0.5)
            .padding(.horizontal, 16)
            .frame(height: 0, alignment: .top)
    }
}

struct SettingsRow<Accessory: View>: View {
    var systemImage: String?
    let title: String
    var subtitle: String?
    @ViewBuilder let accessory: Accessory

    var body: some View {
        HStack(spacing: 14) {
            SettingsRowLabel(systemImage: systemImage, title: title, subtitle: subtitle)
            Spacer(minLength: 0)
            accessory
        }
        .settingsRowPadding()
    }
}

struct SettingsRowLabel: View {
    var systemImage: String?
    let title: String
    var subtitle: String?
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 14) {
            if let systemImage {
                SettingsRowIcon(systemImage: systemImage)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .settingsType(13, .medium)
                    .foregroundStyle(isEnabled ? SnoozyColors.ink : SnoozyColors.secondaryText)
                if let subtitle {
                    Text(subtitle)
                        .settingsType(12)
                        .foregroundStyle(SnoozyColors.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 463, alignment: .leading)
                }
            }
        }
    }
}

struct SettingsRowIcon: View {
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .symbolRenderingMode(.monochrome)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(SnoozyColors.secondaryText)
            .frame(width: 20, height: 20)
            .accessibilityHidden(true)
    }
}

struct SettingsToggleRow: View {
    var systemImage: String?
    let title: String
    var subtitle: String?
    @Binding var isOn: Bool

    var body: some View {
        SettingsRow(systemImage: systemImage, title: title, subtitle: subtitle) {
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(SnoozySwitchStyle())
                .accessibilityHint(subtitle ?? "")
        }
    }
}

struct SettingsNote: View {
    let text: String
    var lineSpacing: CGFloat = 1

    var body: some View {
        Text(text)
            .settingsType(12, lineSpacing: lineSpacing)
            .foregroundStyle(SnoozyColors.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SettingsHint: View {
    let systemImage: String
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(SnoozyColors.secondaryText)
                .frame(width: 15, height: 15)
                .accessibilityHidden(true)
            SettingsNote(text: text)
        }
        .padding(.horizontal, 2)
        .padding(.top, -4)
    }
}

struct SettingsWarning: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            SettingsWarningSymbol()
            Text(text)
                .settingsType(12)
                .foregroundStyle(SnoozyColors.ink)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct SettingsWarningSymbol: View {
    var body: some View {
        Image(systemName: "exclamationmark.triangle")
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(SettingsStyle.warning)
            .accessibilityHidden(true)
    }
}

struct SettingsStatusDot: View {
    let color: Color
    var rim = Color.clear

    var body: some View {
        Circle()
            .fill(color)
            .overlay(Circle().strokeBorder(rim, lineWidth: 0.5))
            .frame(width: 7, height: 7)
            .accessibilityHidden(true)
    }
}

struct SettingsChipToggleStyle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 5) {
                if configuration.isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .semibold))
                        .frame(width: 13, height: 13)
                }
                configuration.label
            }
        }
        .buttonStyle(SettingsChipStyle(isSelected: configuration.isOn && isEnabled))
        .focusEffectDisabled()
        .accessibilityAddTraits(.isToggle)
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

private struct SettingsChipStyle: ButtonStyle {
    let isSelected: Bool
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 14)
            .frame(height: 28)
            .foregroundStyle(ink)
            .background(Capsule().fill(isSelected ? SnoozyColors.button : SnoozyColors.neutralButton))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .modifier(SnoozyFocusRing(shape: Capsule()))
            .contentShape(Capsule())
    }

    private var ink: Color {
        guard isEnabled else { return SnoozyColors.secondaryText }
        return isSelected ? SnoozyColors.buttonInk : SnoozyColors.ink
    }
}

struct HiddenWindowToolbarBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content.toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        } else {
            content
        }
    }
}

struct SettingsPaneScroll<Content: View>: View {
    var topInset: CGFloat = 20
    var bottomInset: CGFloat = 22
    var spacing: CGFloat = 18
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing) {
                content
            }
            .padding(.horizontal, 24)
            .padding(.top, topInset)
            .padding(.bottom, bottomInset)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxHeight: SettingsStyle.maximumPaneHeight)
        .fixedSize(horizontal: false, vertical: true)
    }
}
