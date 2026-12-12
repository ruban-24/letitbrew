import AppKit
import LetItBrewAppCore
import SwiftUI

enum SessionTextMeasure {
    private static var timeFont: NSFont { .monospacedDigitSystemFont(ofSize: 12, weight: .medium) }
    private static var detailFont: NSFont { .monospacedDigitSystemFont(ofSize: 12, weight: .regular) }

    static func width(_ text: String) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: timeFont]).width
    }

    static func detailLineCount(_ text: String, width: CGFloat) -> Int {
        let font = detailFont
        let bounds = (text as NSString).boundingRect(
            with: NSSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font]
        )
        let lineHeight = font.ascender - font.descender + font.leading
        return max(1, Int((bounds.height / lineHeight).rounded()))
    }
}

struct SessionButtonAnchorKey: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]

    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

struct SessionActions {
    let open: @MainActor (MenuSessionPresentation) -> Void
    let showDetails: @MainActor (MenuSessionPresentation) -> Void
    let stopTracking: @MainActor (MenuSessionPresentation) -> Void

    @MainActor
    func activate(_ session: MenuSessionPresentation) {
        if session.agentPID == nil {
            showDetails(session)
        } else {
            open(session)
        }
    }
}

struct SessionFocus {
    let keyboard: FocusState<MenuFocus?>.Binding
    let accessibility: AccessibilityFocusState<MenuFocus?>.Binding
}

extension View {
    func menuFocus(_ focus: SessionFocus, _ value: MenuFocus) -> some View {
        focused(focus.keyboard, equals: value)
            .accessibilityFocused(focus.accessibility, equals: value)
    }
}

private extension View {
    func sessionContextMenu(_ session: MenuSessionPresentation, _ actions: SessionActions) -> some View {
        contextMenu {
            if session.agentPID != nil {
                Button("Show Session’s App") { actions.open(session) }
            }
            Button("Stop tracking") { actions.stopTracking(session) }
        }
    }

    func sessionFocusRing(_ isFocused: Bool, on surface: MenuSurface) -> some View {
        overlay {
            if isFocused {
                Capsule().inset(by: -4).strokeBorder(
                    surface == .notch ? SnoozyColors.moon : SnoozyColors.accent, lineWidth: 2
                )
            }
        }
    }

    func activatesOnReturn(_ action: @escaping () -> Void) -> some View {
        onKeyPress(.return) {
            action()
            return .handled
        }
    }
}

struct SessionButtonsLayout: Layout {
    let lines: [Range<Int>]

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let widths = lines.map { lineWidth($0, subviews) }
        let count = CGFloat(lines.count)
        return CGSize(
            width: widths.max() ?? 0,
            height: count * SessionButtonMetrics.height + max(0, count - 1) * SessionButtonMetrics.spacing
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (row, line) in lines.enumerated() {
            var x = bounds.maxX - lineWidth(line, subviews)
            let y = bounds.minY + CGFloat(row) * (SessionButtonMetrics.height + SessionButtonMetrics.spacing)
            for index in line {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + SessionButtonMetrics.spacing
            }
        }
    }

    private func lineWidth(_ line: Range<Int>, _ subviews: Subviews) -> CGFloat {
        line.reduce(CGFloat(line.count - 1) * SessionButtonMetrics.spacing) {
            $0 + subviews[$1].sizeThatFits(.unspecified).width
        }
    }
}

struct SessionFolderRow: View {
    let folder: SessionFolderPlan
    let repeatsName: Bool
    let contents: MenuBoardContents
    let focus: SessionFocus
    let actions: SessionActions
    @ObservedObject var card: SessionCardController
    @Environment(\.menuSurface) private var surface

    private var isNotch: Bool { surface == .notch }

    var body: some View {
        let sessions = folder.sessions(in: contents)
        let tiedIDs = SessionTiePolicy.tiedIDs(in: sessions)
        let sharesCue = folder.sharedCue(in: contents) != nil
        HStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "folder")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText)
                    .frame(width: 17, height: 17)
                Text(folder.project)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(height: 18)
            }
            .help(folder.id)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityHidden(true)

            if let cue = folder.sharedCue {
                HStack(spacing: 5) {
                    StatusDot(color: SnoozyColors.quietGrey, size: 6)
                    Text(cue.rawValue)
                        .font(.system(size: 12))
                        .foregroundStyle(isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText)
                        .fixedSize()
                        .frame(height: 17)
                }
                .padding(.trailing, 14 - SessionButtonMetrics.spacing)
                .opacity(sharesCue ? 1 : 0)
                .accessibilityHidden(true)
            }

            SessionButtonsLayout(lines: folder.lines) {
                ForEach(folder.slots) { slot in
                    if let session = contents.session(slot.id) {
                        SessionTimeButton(
                            slot: slot,
                            session: session,
                            isTied: tiedIDs.contains(slot.id),
                            isSelected: card.selectedID == slot.id,
                            sharesCue: sharesCue,
                            focus: focus,
                            actions: actions,
                            card: card
                        )
                    } else {
                        Color.clear
                            .frame(width: slot.width, height: SessionButtonMetrics.height)
                            .accessibilityHidden(true)
                    }
                }
            }
            .fixedSize()
            .padding(.leading, SessionButtonMetrics.spacing)
        }
        .padding(.horizontal, isNotch ? 12 : 10)
        .frame(height: folder.height)
        .background {
            if isNotch {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(SnoozyColors.notchRow)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(SessionSpeech.folder(
            project: folder.project, path: folder.id, count: sessions.count, repeats: repeatsName
        ))
    }
}

private struct RoundLogoWell: View {
    let toolID: String
    let side: CGFloat
    let logoSide: CGFloat

    var body: some View {
        AgentLogo(toolID: toolID)
            .frame(width: logoSide, height: logoSide)
            .frame(width: side, height: side)
            .background(Circle().fill(AgentLogo.wellFill(toolID: toolID, light: SnoozyColors.logoWell)))
            .overlay(Circle().strokeBorder(
                toolID == "pi" ? SnoozyColors.piWellEdge : SnoozyColors.logoWellEdge, lineWidth: 0.5
            ))
    }
}

private struct SessionTimeButton: View {
    let slot: SessionButtonSlot
    let session: MenuSessionPresentation
    let isTied: Bool
    let isSelected: Bool
    let sharesCue: Bool
    let focus: SessionFocus
    let actions: SessionActions
    let card: SessionCardController
    @Environment(\.menuSurface) private var surface
    @State private var isHovered = false
    @State private var pressed: MenuSessionPresentation?

    var body: some View {
        Button(action: activate) { label }
            .buttonStyle(SessionTimeButtonStyle(
                surface: surface,
                width: slot.width,
                isHovered: isHovered,
                isSelected: isSelected,
                isFocused: focus.keyboard.wrappedValue == .open(slot.id),
                onPress: { pressed = session }
            ))
            .focusEffectDisabled()
            .menuFocus(focus, .open(slot.id))
            .activatesOnReturn { actions.activate(session) }
            .onContinuousHover(coordinateSpace: .named(MenuBarContentView.surfaceSpace)) { phase in
                switch phase {
                case .active(let point):
                    isHovered = true
                    card.update { $0.pointerMoved(over: slot.id, at: point) }
                case .ended:
                    isHovered = false
                    card.update { $0.pointerLeft(slot.id) }
                }
            }
            .sessionContextMenu(session, actions)
            .accessibilityLabel(SessionSpeech.openControl(session, shortID: slot.shortID))
            .accessibilityHint(session.agentPID == nil
                ? "Shows session details and Stop tracking"
                : "Shows the app running this session")
            .accessibilityAction(named: "Stop tracking") { actions.stopTracking(session) }
            .overlay(alignment: .trailing) {
                Button { actions.stopTracking(session) } label: {
                    Color.clear.frame(width: 1, height: SessionButtonMetrics.height)
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .allowsHitTesting(false)
                .menuFocus(focus, .stopTracking(slot.id))
                .activatesOnReturn { actions.stopTracking(session) }
                .accessibilityLabel(SessionSpeech.stopTracking(session, shortID: slot.shortID))
                .accessibilityHint("The agent keeps running")
            }
            .anchorPreference(key: SessionButtonAnchorKey.self, value: .bounds) {
                isSelected ? [slot.id: $0] : [:]
            }
            .background(Color.clear.padding(-4).id(MenuFocus.open(slot.id)))
    }

    private func activate() {
        actions.activate(pressed ?? session)
        pressed = nil
    }

    private var label: some View {
        let time = slot.time(for: session, measure: SessionTextMeasure.width)
        return HStack(spacing: 0) {
            well
            if slot.hasEye {
                Image(systemName: "eye")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(detailColor)
                    .frame(width: 14, height: 14)
                    .opacity(session.isMonitoring ? 1 : 0)
                    .padding(.leading, 4)
            }
            if let cue = slot.cue {
                Text(cue.rawValue)
                    .font(.system(size: 12))
                    .foregroundStyle(detailColor)
                    .fixedSize()
                    .opacity(SessionQuietCue(session.state) == cue ? 1 : 0)
                    .padding(.leading, SessionButtonMetrics.cueGap)
            }
            timeText(time)
                .padding(.leading, gap(before: time))
        }
        .padding(.leading, isClock(time) ? 3 : 4)
        .padding(.trailing, isClock(time) ? 3 : 9)
    }

    private var well: some View {
        RoundLogoWell(toolID: session.toolID, side: 22, logoSide: 16)
            .overlay(alignment: .bottomTrailing) { lateCue }
    }

    @ViewBuilder
    private var lateCue: some View {
        if session.isWaiting {
            StatusDot(color: SnoozyColors.orange, size: 6)
        } else if session.isMonitoring, !slot.hasEye {
            Image(systemName: "eye")
                .font(.system(size: 7, weight: .medium))
                .foregroundStyle(SnoozyColors.logoFallback)
                .padding(1)
                .background(Capsule().fill(SnoozyColors.logoWell))
                .offset(x: 3, y: 2)
        } else if let cue = SessionQuietCue(session.state), slot.cue != cue, !sharesCue {
            StatusDot(color: SnoozyColors.quietGrey, size: 6)
        }
    }

    private var detailColor: Color {
        if isSelected { return SnoozyColors.buttonInk }
        return surface == .notch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText
    }

    @ViewBuilder
    private func timeText(_ time: SessionTimeText?) -> some View {
        VStack(spacing: 0) {
            switch time {
            case .regular(let text):
                Text(text)
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .frame(height: isTied ? 14 : 17)
            case .clock(let text):
                Text(text)
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .frame(height: 14)
            case nil:
                EmptyView()
            }
            if isTied {
                Text(slot.shortID)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(detailColor)
                    .frame(height: 12)
            }
        }
        .fixedSize()
    }

    private func isClock(_ time: SessionTimeText?) -> Bool {
        if case .clock = time { return true }
        return false
    }

    private func gap(before time: SessionTimeText?) -> CGFloat {
        if isClock(time) { return 3 }
        return slot.hasEye ? 4 : 6
    }
}

private struct SessionTimeButtonStyle: ButtonStyle {
    let surface: MenuSurface
    let width: CGFloat
    let isHovered: Bool
    let isSelected: Bool
    let isFocused: Bool
    let onPress: () -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(ink)
            .frame(width: width, height: SessionButtonMetrics.height)
            .background(fill, in: Capsule())
            .overlay {
                if isHovered, !isSelected {
                    Capsule().strokeBorder(highlight, lineWidth: 1)
                } else if !isSelected {
                    Capsule().strokeBorder(SnoozyColors.edge, lineWidth: 0.5)
                }
            }
            .overlay {
                if configuration.isPressed {
                    Capsule().strokeBorder(ink, lineWidth: 1.5)
                }
            }
            .sessionFocusRing(isFocused, on: surface)
            .contentShape(Capsule())
            .onChange(of: configuration.isPressed) { _, isPressed in
                if isPressed { onPress() }
            }
    }

    private var isNotch: Bool { surface == .notch }

    private var highlight: Color { isNotch ? SnoozyColors.moon : SnoozyColors.accent }

    private var ink: Color {
        if isSelected { return SnoozyColors.buttonInk }
        return isNotch ? .white : SnoozyColors.ink
    }

    private var fill: Color {
        if isSelected { return SnoozyColors.button }
        if isNotch { return SnoozyColors.notchButton }
        return isHovered ? SnoozyColors.neutralButton : SnoozyColors.inset
    }
}

private struct StopTrackingStyle: ButtonStyle {
    let surface: MenuSurface
    let isFocused: Bool
    var isVisible = true
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(ink)
            .background(isHovered ? SnoozyColors.button : restFill, in: Capsule())
            .overlay {
                if configuration.isPressed {
                    Capsule().strokeBorder(ink, lineWidth: 1.5)
                }
            }
            .sessionFocusRing(isFocused, on: surface)
            .opacity(isVisible ? 1 : 0)
            .contentShape(Capsule())
            .onHover { isHovered = $0 }
    }

    private var ink: Color {
        if isHovered { return SnoozyColors.buttonInk }
        return surface == .notch ? .white : SnoozyColors.ink
    }

    private var restFill: Color {
        surface == .notch ? SnoozyColors.notchButton : SnoozyColors.neutralButton
    }
}

struct WaitingSessionRow: View {
    let item: MenuRepositorySessionPresentation
    let showsShortID: Bool
    let focus: SessionFocus
    let actions: SessionActions
    @Environment(\.menuSurface) private var surface
    @State private var isHovered = false
    @State private var pressed: MenuSessionPresentation?

    private var session: MenuSessionPresentation { item.session }
    private var isNotch: Bool { surface == .notch }
    private var openFocus: MenuFocus { .open(item.id) }
    private var stopFocus: MenuFocus { .stopTracking(item.id) }

    private var showsStop: Bool {
        isHovered || focus.keyboard.wrappedValue?.sessionID == item.id
            || focus.accessibility.wrappedValue?.sessionID == item.id
    }

    var body: some View {
        HStack(spacing: 8) {
            if session.agentPID == nil {
                summary
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(SessionSpeech.session(session, shortID: item.shortID))
                    .accessibilityAction(named: "Stop tracking") { actions.stopTracking(session) }
            } else {
                Button {
                    actions.open(pressed ?? session)
                    pressed = nil
                } label: {
                    summary.contentShape(Rectangle())
                }
                .buttonStyle(PressReportingStyle { pressed = session })
                .focusEffectDisabled()
                .menuFocus(focus, openFocus)
                .activatesOnReturn { actions.open(session) }
                .help("Show this session’s app")
                .accessibilityLabel(SessionSpeech.openControl(session, shortID: item.shortID))
                .accessibilityHint("Shows the app running this session")
                .accessibilityAction(named: "Stop tracking") { actions.stopTracking(session) }
            }

            ZStack(alignment: .trailing) {
                Text((session.isWaiting ? session.waitingTime : session.activeTime)?.text ?? "")
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(isNotch ? SnoozyColors.notchFaint : SnoozyColors.tertiaryText)
                    .lineLimit(1)
                    .opacity(showsStop ? 0 : 1)
                    .accessibilityHidden(true)
                Button { actions.stopTracking(session) } label: {
                    Image(systemName: "eye.slash")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(StopTrackingStyle(
                    surface: surface,
                    isFocused: focus.keyboard.wrappedValue == stopFocus,
                    isVisible: showsStop
                ))
                .focusEffectDisabled()
                .allowsHitTesting(showsStop)
                .menuFocus(focus, stopFocus)
                .activatesOnReturn { actions.stopTracking(session) }
                .help("Stop tracking")
                .accessibilityLabel(SessionSpeech.stopTracking(session, shortID: item.shortID))
                .accessibilityHint("The agent keeps running")
            }
            .frame(width: 52, alignment: .trailing)
        }
        .padding(.horizontal, isNotch ? 12 : 10)
        .frame(height: MenuBoardMetrics.rowHeight)
        .background { background }
        .overlay {
            if focus.keyboard.wrappedValue == openFocus {
                shape.inset(by: 2).strokeBorder(isNotch ? SnoozyColors.moon : SnoozyColors.accent, lineWidth: 2)
            }
        }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .sessionContextMenu(session, actions)
        .id(openFocus)
        .accessibilityElement(children: .contain)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: isNotch ? 12 : 10, style: .continuous)
    }

    @ViewBuilder
    private var background: some View {
        if session.isWaiting {
            shape.fill(SnoozyColors.needsYouFill)
                .overlay(shape.strokeBorder(SnoozyColors.needsYouStroke, lineWidth: 0.5))
        } else if isNotch {
            shape.fill(SnoozyColors.notchRow)
        }
    }

    private var summary: some View {
        HStack(spacing: 10) {
            AgentLogoWell(toolID: session.toolID, side: 32)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 7) {
                    Text(session.project)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if showsShortID {
                        Text(item.shortID)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText)
                            .fixedSize()
                    }
                }
                .frame(height: 18)
                HStack(spacing: 5) {
                    StatusDot(color: dotColor, size: 6)
                    HStack(spacing: 0) {
                        Text(session.toolName)
                            .truncationMode(.middle)
                        Text(" · \(session.stateText)")
                            .fixedSize()
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(detailColor)
                    .lineLimit(1)
                }
                .frame(height: 17)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var dotColor: Color {
        if session.isWaiting { return SnoozyColors.orange }
        return session.isWorking ? SnoozyColors.connected : SnoozyColors.quietGrey
    }

    private var detailColor: Color {
        if session.isWaiting { return SnoozyColors.needsYouText }
        return isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText
    }
}

private struct PressReportingStyle: ButtonStyle {
    let onPress: () -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, isPressed in
                if isPressed { onPress() }
            }
    }
}

struct SessionCardView: View {
    let session: MenuSessionPresentation
    let shortID: String
    let placement: SessionCardPlacement
    let isStopFocused: Bool
    let actions: SessionActions
    let onHover: (Bool) -> Void
    @Environment(\.menuSurface) private var surface
    @State private var pressed: MenuSessionPresentation?

    private var isNotch: Bool { surface == .notch }

    static func height(for session: MenuSessionPresentation, on surface: MenuSurface) -> CGFloat {
        let chrome: CGFloat = 20 + 118 + 8 + 32 + 10
        let mark: CGFloat = session.isMonitoring ? 19 : 11
        let lines = SessionTextMeasure.detailLineCount(
            detail(of: session), width: SessionCardPlacement.width(on: surface) - chrome - mark
        )
        return SessionCardPlacement.height + CGFloat(lines - 1) * SessionCardPlacement.extraLineHeight
    }

    private static func detail(of session: MenuSessionPresentation) -> String {
        let state = session.isMonitoring ? "Monitoring" : session.stateText
        let time = session.isWaiting ? session.waitingTime : session.activeTime
        return [state, time?.text].compactMap { $0 }.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 8) {
            if session.agentPID == nil {
                details
            } else {
                Button {
                    actions.open(pressed ?? session)
                    pressed = nil
                } label: {
                    details.contentShape(Rectangle())
                }
                .buttonStyle(PressReportingStyle { pressed = session })
                .focusable(false)
            }
            Button { actions.stopTracking(session) } label: {
                HStack(spacing: 5) {
                    Image(systemName: "eye.slash")
                        .font(.system(size: 10.5, weight: .medium))
                        .frame(width: 15, height: 15)
                    Text("Stop tracking")
                        .fixedSize()
                }
                .frame(width: 118, height: isNotch ? 28 : 26)
            }
            .buttonStyle(StopTrackingStyle(surface: surface, isFocused: isStopFocused))
            .focusable(false)
        }
        .padding(10)
        .frame(width: placement.frame.width, height: placement.frame.height)
        .background {
            shape
                .fill(SnoozyColors.card)
                .shadow(color: SnoozyColors.cardShadow, radius: 1, y: 1)
                .shadow(color: SnoozyColors.hintShadow, radius: 10, y: 8)
        }
        .overlay { shape.stroke(SnoozyColors.edge, lineWidth: 0.5) }
        .contentShape(Rectangle())
        .onHover(perform: onHover)
        .accessibilityHidden(true)
    }

    private var shape: SessionCardShape {
        SessionCardShape(pointerX: placement.pointerX, pointsDown: placement.isAbove)
    }

    private var details: some View {
        HStack(spacing: 10) {
            RoundLogoWell(toolID: session.toolID, side: 32, logoSide: 22)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 7) {
                    Text(session.toolName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Group {
                        Text(shortID)
                            .font(.system(size: 12, design: .monospaced))
                        if session.agentPID != nil {
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 11, weight: .semibold))
                                .frame(width: 13, height: 13)
                        }
                    }
                    .fixedSize()
                    .foregroundStyle(mutedColor)
                }
                .frame(height: 18)
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    stateMark
                    Text(Self.detail(of: session))
                        .font(.system(size: 12).monospacedDigit())
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(mutedColor)
                .frame(minHeight: 17)
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var stateMark: some View {
        if session.isMonitoring {
            Image(systemName: "eye")
                .font(.system(size: 11, weight: .medium))
                .frame(width: 14)
        } else {
            StatusDot(color: dotColor, size: 6)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1.5 }
        }
    }

    private var mutedColor: Color {
        isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText
    }

    private var dotColor: Color {
        if session.isWaiting { return SnoozyColors.orange }
        return session.isWorking ? SnoozyColors.connected : SnoozyColors.quietGrey
    }
}

private struct SessionCardShape: Shape {
    let pointerX: CGFloat
    let pointsDown: Bool

    func path(in rect: CGRect) -> Path {
        let edge = pointsDown ? rect.maxY : rect.minY
        let halfDiagonal = 5 * CGFloat(2).squareRoot()
        let tip = pointsDown ? edge + halfDiagonal : edge - halfDiagonal
        var pointer = Path()
        pointer.move(to: CGPoint(x: rect.minX + pointerX - halfDiagonal, y: edge))
        pointer.addLine(to: CGPoint(x: rect.minX + pointerX, y: tip))
        pointer.addLine(to: CGPoint(x: rect.minX + pointerX + halfDiagonal, y: edge))
        pointer.closeSubpath()
        return Path(roundedRect: rect, cornerRadius: 13, style: .continuous).union(pointer)
    }
}
