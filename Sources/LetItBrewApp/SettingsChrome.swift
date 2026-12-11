import AppKit
import SwiftUI

enum SettingsStyle {
    static let width: CGFloat = 660

    static let tabInk = SnoozyColors.dynamic(light: 0x6B708C, dark: 0xA9AECB)
    static let headerLine = SnoozyColors.dynamic(light: 0x000000, dark: 0x000000, lightAlpha: 0.12, darkAlpha: 0.5)
    static let card = SnoozyColors.dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, darkAlpha: 0.06)
    static let cardLine = SnoozyColors.dynamic(light: 0x1B2350, dark: 0xFFFFFF, lightAlpha: 0.12, darkAlpha: 0.1)
    static let rowLine = SnoozyColors.dynamic(light: 0x1B2350, dark: 0xFFFFFF, lightAlpha: 0.1, darkAlpha: 0.08)
    static let ghostFill = SnoozyColors.dynamic(light: 0x1F2A66, dark: 0xFFFFFF, lightAlpha: 0.08, darkAlpha: 0.12)
    static let ghostInk = SnoozyColors.dynamic(light: 0x1F2A66, dark: 0xE6E8FA)
    static let chipFill = SnoozyColors.dynamic(light: 0x1F2A66, dark: 0xFFFFFF, lightAlpha: 0.07, darkAlpha: 0.1)
    static let destructive = SnoozyColors.dynamic(light: 0xD93B30, dark: 0xE5534B)
    static let destructiveText = SnoozyColors.dynamic(light: 0xC0392B, dark: 0xFF7A6E)
    static let connected = SnoozyColors.dynamic(light: 0x2FB35A, dark: 0x4CC873)
    static let connectedText = SnoozyColors.dynamic(light: 0x2A8A4A, dark: 0x6BD68C)
    static let waiting = SnoozyColors.dynamic(light: 0xE8B931, dark: 0xF6D36B)
    static let attentionText = SnoozyColors.dynamic(light: 0xA84A0C, dark: 0xFFA463)
    static let muted = SnoozyColors.dynamic(light: 0x9AA0BC, dark: 0x8D92B0)
    static let field = SnoozyColors.dynamic(light: 0xF1F2F8, dark: 0xFFFFFF, darkAlpha: 0.08)
}

struct SettingsTabBar: View {
    @Binding var selection: SettingsPane

    var body: some View {
        HStack(spacing: 6) {
            ForEach(SettingsPane.allCases) { pane in
                tab(pane)
            }
        }
        .padding(.top, 4)
        .padding(.bottom, 9)
        .frame(maxWidth: .infinity)
        .background(alignment: .bottom) {
            LinearGradient(
                colors: [SnoozyColors.settingsHeaderTop, SnoozyColors.settingsHeaderBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            .overlay(alignment: .bottom) {
                SettingsStyle.headerLine.frame(height: 0.5)
            }
            .overlay(alignment: .top) {
                Text(selection.title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(SnoozyColors.ink)
                    .padding(.top, 8)
                    .accessibilityHidden(true)
            }
            .ignoresSafeArea(edges: .top)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Settings sections")
    }

    private func tab(_ pane: SettingsPane) -> some View {
        let isSelected = pane == selection
        return Button {
            selection = pane
        } label: {
            VStack(spacing: 2) {
                Image(systemName: pane.systemImage)
                    .font(.system(size: 14, weight: .medium))
                    .frame(height: 18)
                Text(pane.title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 9)
            .foregroundStyle(isSelected ? SnoozyColors.buttonInk : SettingsStyle.tabInk)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(SnoozyColors.button)
                        .shadow(color: SnoozyColors.navy.opacity(0.25), radius: 3, y: 2)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(pane.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("settings-tab-\(pane.id)")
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
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                Text(title)
                    .font(.system(size: 13, weight: .bold))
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

extension View {
    func settingsCard() -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return background(shape.fill(SettingsStyle.card))
            .overlay(shape.strokeBorder(SettingsStyle.cardLine, lineWidth: 0.5))
    }

    func settingsRowPadding() -> some View {
        padding(.horizontal, 14).padding(.vertical, 10)
    }
}

struct SettingsRowDivider: View {
    var body: some View {
        SettingsStyle.rowLine.frame(height: 0.5)
    }
}

struct SettingsRow<Accessory: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder let accessory: Accessory

    var body: some View {
        HStack(spacing: 12) {
            SettingsRowLabel(title: title, subtitle: subtitle)
            Spacer(minLength: 8)
            accessory
        }
        .settingsRowPadding()
    }
}

struct SettingsRowLabel: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 13))
                .foregroundStyle(SnoozyColors.ink)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(SnoozyColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct SettingsToggleRow: View {
    let title: String
    var subtitle: String?
    @Binding var isOn: Bool

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle) {
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .accessibilityHint(subtitle ?? "")
        }
    }
}

struct SettingsNote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(SnoozyColors.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SettingsStatusDot: View {
    let color: Color

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 7, height: 7)
            .accessibilityHidden(true)
    }
}

struct SnoozyButtonStyle: ButtonStyle {
    enum Kind {
        case primary
        case ghost
        case destructive
    }

    var kind = Kind.ghost
    var fillsWidth = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(height: 28)
            .frame(maxWidth: fillsWidth ? .infinity : nil)
            .foregroundStyle(ink)
            .background(Capsule().fill(fill))
            .contentShape(Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.45)
    }

    private var fill: Color {
        switch kind {
        case .primary: SnoozyColors.button
        case .ghost: SettingsStyle.ghostFill
        case .destructive: SettingsStyle.destructive
        }
    }

    private var ink: Color {
        switch kind {
        case .primary: SnoozyColors.buttonInk
        case .ghost: SettingsStyle.ghostInk
        case .destructive: .white
        }
    }
}

struct SettingsChipToggleStyle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 4) {
                if configuration.isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                }
                configuration.label
            }
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 10)
            .frame(height: 28)
            .foregroundStyle(configuration.isOn ? SnoozyColors.buttonInk : SnoozyColors.ink)
            .background(Capsule().fill(configuration.isOn ? SnoozyColors.button : SettingsStyle.chipFill))
            .contentShape(Capsule())
            .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

struct SettingsLinkChipStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 12)
            .frame(height: 28)
            .foregroundStyle(SnoozyColors.ink)
            .background(Capsule().fill(SettingsStyle.chipFill))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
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
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                content
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}
