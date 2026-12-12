import AppKit
import LetItBrewAppCore
import LetItBrewCore
import SwiftUI

extension View {
    @MainActor
    func refreshesOnActivationAndPowerChanges(_ model: LetItBrewAppModel) -> some View {
        onReceive(NotificationCenter.default.publisher(
            for: NSApplication.didBecomeActiveNotification
        )) { _ in
            model.applicationDidBecomeActive()
        }
        .onReceive(NotificationCenter.default.publisher(
            for: Notification.Name.NSProcessInfoPowerStateDidChange
        )) { _ in
            model.refreshNow()
        }
    }
}

private struct PopoverHoverHighlight: ViewModifier {
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .background(
                isHovered ? Color.primary.opacity(0.08) : .clear,
                in: RoundedRectangle(cornerRadius: 6)
            )
            .onHover { isHovered = $0 }
    }
}

private extension View {
    func popoverHoverHighlight() -> some View {
        modifier(PopoverHoverHighlight())
    }
}

struct MenuBarContentView: View {
    static let surfaceSpace = "menu-surface"
    private static let menuWidth: CGFloat = 380
    var surface: MenuSurface = .menu
    @EnvironmentObject private var model: LetItBrewAppModel
    @Environment(\.openSettings) private var openSettings
    @Environment(\.dismissMenuSurface) private var dismissSurface
    @Environment(\.sessionCardHost) private var cardHost
    @Environment(\.controlActiveState) private var controlActiveState
    @StateObject private var card = SessionCardController()
    @State private var openPlan: MenuBoardPlan?
    @FocusState private var focus: MenuFocus?
    @AccessibilityFocusState private var accessibilityFocus: MenuFocus?

    var body: some View {
        Group {
            if case .report = model.uninstallState {
                uninstallRecovery
            } else {
                ordinaryContent
            }
        }
        .environment(\.menuSurface, surface)
        .background(isNotch ? Color.clear : SnoozyColors.card)
    }

    private var isNotch: Bool { surface == .notch }

    private var ordinaryContent: some View {
        VStack(spacing: isNotch ? 12 : 0) {
            ForEach(sections, id: \.self) { section in
                sectionView(section)
            }
        }
        .frame(width: isNotch ? nil : Self.menuWidth)
        .coordinateSpace(.named(Self.surfaceSpace))
        .overlayPreferenceValue(SessionButtonAnchorKey.self, alignment: .topLeading) { sessionCard($0) }
        .background(SurfaceVisibilityReader { $0 ? surfaceOpened() : surfaceClosed() })
        .onAppear {
            card.handlesEscape = !isNotch
            cardHost?(card)
            surfaceOpened()
        }
        .onDisappear {
            surfaceClosed()
            cardHost?(nil)
            model.cancelUpdate(from: .menuBar)
        }
        .onChange(of: model.hasLoadedSessionSnapshot) { surfaceOpened() }
        .onChange(of: boardContents) { boardContentsChanged() }
        .onChange(of: controlActiveState) { _, state in
            if state == .inactive { card.update { $0.dismiss() } }
        }
        .onReceive(card.focusRequests) { target in
            focus = target
            if accessibilityFocus != nil { accessibilityFocus = target }
        }
        .task { model.refreshNow() }
        .confirmationDialog(
            updateConfirmationTitle,
            isPresented: updateConfirmationBinding,
            titleVisibility: .visible
        ) {
            Button("Install Update") { model.confirmUpdate() }
            Button("Cancel", role: .cancel) { model.cancelUpdate(from: .menuBar) }
        } message: {
            Text(updateConfirmationMessage)
        }
    }

    private var sections: [MenuSection] {
        MenuSectionOrderPolicy.sections(
            surface: surface,
            hasWaiting: boardPlan?.hasWaiting ?? false
        )
    }

    @ViewBuilder
    private func sectionView(_ section: MenuSection) -> some View {
        switch section {
        case .header:
            if isNotch {
                notchHeader
            } else {
                menuHeader
            }
        case .keepAwake:
            KeepAwakeRowView()
                .padding(.horizontal, isNotch ? 0 : 16)
                .padding(.top, isNotch ? 0 : 6)
                .padding(.bottom, isNotch ? 0 : 10)
        case .notices:
            notices
        case .board:
            if let plan = boardPlan, !plan.rows.isEmpty {
                if isNotch {
                    sessionBoard(plan)
                } else {
                    sessionBoard(plan)
                        .padding(.vertical, 4)
                        .overlay(alignment: plan.hasWaiting ? .bottom : .top) {
                            hairline(SnoozyColors.divider)
                        }
                }
            }
        case .alertsTip:
            if model.showsAlertsTip {
                if isNotch {
                    notchAlertsTip
                } else {
                    menuAlertsTip
                }
            }
        case .footer:
            if isNotch {
                notchFooter
            } else {
                footer
            }
        }
    }

    private var uninstallRecovery: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                WarningSymbol()
                Text("Uninstall needs attention")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
            Text("Cleanup still needs your attention. Open the instructions to finish and quit Snoozy.")
                .font(.system(size: 12))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText)
            Button("Show Cleanup Instructions") { showSettings() }
                .buttonStyle(SnoozyButtonStyle(kind: .primary, surface: surface))
        }
        .padding(isNotch ? 0 : 16)
        .frame(width: isNotch ? nil : Self.menuWidth, alignment: .leading)
    }

    private var header: MenuHeaderPresentation {
        let state: MenuHeaderState = switch model.presentationState {
        case .awake: .awake
        case .idle: .idle
        case .paused: .paused
        }
        return MenuHeaderPresentationPolicy.resolve(
            MenuHeaderInput(
                state: state,
                awakeSince: model.awakeSince,
                lastStretch: model.lastStretch,
                rows: model.sessions,
                holdCount: model.holdRows.count,
                releaseConstraint: model.releaseConstraint,
                manualSessionDetail: model.manualSessionHeaderDetail,
                batteryPercentOnBattery: model.currentPower.onBattery ? model.currentPower.batteryPercent : nil
            ),
            formatTime: { $0.formatted(date: .omitted, time: .shortened) }
        )
    }

    private var menuHeader: some View {
        let header = header
        return VStack(alignment: .leading, spacing: 0) {
            eyebrow(header)
            headline(header)
                .padding(.trailing, 52)
            if let detail = header.detail {
                detailLine(header, text: detail)
                    .padding(.top, 6)
            }
            if let attention = batteryAttention {
                batteryAttentionLine(attention)
                    .padding(.top, 4)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: MenuSkyBand.height, alignment: .leading)
        .overlay(alignment: .topTrailing) {
            enabledSwitch
                .padding(.top, 14)
                .padding(.trailing, 18)
                .accessibilitySortPriority(-1)
        }
        .accessibilityElement(children: .contain)
        .background { MenuSkyBand() }
        .overlay(alignment: .bottom) { hairline(SnoozyColors.edge) }
    }

    private var notchHeader: some View {
        let header = header
        return HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                eyebrow(header)
                if case .awakeFor = header.headline {
                    HStack(spacing: 16) {
                        headline(header)
                        notchDetailLine(header)
                    }
                    .frame(maxWidth: NotchNightSky.clearWidth, alignment: .leading)
                } else {
                    headline(header)
                    notchDetailLine(header)
                }
                if let attention = batteryAttention {
                    batteryAttentionLine(attention)
                        .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            enabledSwitch
        }
        .frame(minHeight: 56)
    }

    private func eyebrow(_ header: MenuHeaderPresentation) -> some View {
        HStack(spacing: 7) {
            if !isNotch, header.isLive {
                MoonDot(glows: true)
            }
            Text(header.eyebrow)
                .font(.system(size: 10.5, weight: .bold))
                .tracking(1)
                .foregroundStyle(mutedColor)
        }
        .frame(height: 14)
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func headline(_ header: MenuHeaderPresentation) -> some View {
        switch header.headline {
        case .awakeFor(let since):
            AwakeDurationText(since: since)
                .font(.system(size: isNotch ? 34 : 36, weight: .bold))
                .tracking(-1.1)
                .foregroundStyle(isNotch ? SnoozyColors.moon : SnoozyColors.menuTime)
                .lineLimit(1)
                .fixedSize()
                .frame(height: isNotch ? 40 : 42)
        case .text(let title):
            Text(title)
                .font(.system(size: isNotch ? 21 : 23, weight: .bold))
                .tracking(-0.6)
                .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(height: isNotch ? 34 : 38)
        }
    }

    private func detailLine(_ header: MenuHeaderPresentation, text: String) -> some View {
        HStack(spacing: 6) {
            if header.needsYou {
                StatusDot(color: SnoozyColors.orange)
            } else if !header.agentToolIDs.isEmpty {
                AgentLogoStack(toolIDs: header.agentToolIDs)
            }
            Text(text)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            if let percent = header.batteryPercent {
                batteryLevel(percent)
                    .fixedSize()
                    .padding(.leading, 4)
            }
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(mutedColor)
        .frame(minHeight: 20)
    }

    @ViewBuilder
    private func notchDetailLine(_ header: MenuHeaderPresentation) -> some View {
        if let detail = header.notchDetail {
            HStack(spacing: 7) {
                if header.needsYou {
                    StatusDot(color: SnoozyColors.orange)
                }
                Text(header.batteryPercent == nil ? detail : "\(detail) ·")
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(detail)
                if let percent = header.batteryPercent {
                    batteryLevel(percent)
                        .fixedSize()
                }
            }
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(mutedColor)
            .frame(minHeight: 18)
            .help(batteryPresentation?.text ?? "")
        }
    }

    private func batteryLevel(_ percent: Int) -> some View {
        HStack(spacing: 5) {
            Image(systemName: MenuBatteryIconPolicy.systemImageName(percent: percent))
                .accessibilityHidden(true)
            Text("\(percent)%")
                .monospacedDigit()
        }
        .help(batteryPresentation?.text ?? "")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Battery \(percent)%")
    }

    private var mutedColor: Color {
        isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText
    }

    private var enabledSwitch: some View {
        Toggle("Snoozy enabled", isOn: Binding(
            get: { model.isEnabled },
            set: { model.setEnabled($0) }
        ))
        .toggleStyle(SnoozySwitchStyle(surface: surface))
        .accessibilityHint("Controls whether working agents may keep this Mac awake")
    }

    private var batteryAttention: MenuBatteryPresentation? {
        batteryPresentation.flatMap { $0.isAttention ? $0 : nil }
    }

    private func batteryAttentionLine(_ presentation: MenuBatteryPresentation) -> some View {
        HStack(spacing: 6) {
            WarningSymbol()
            Text(presentation.text)
                .font(.system(size: 12))
                .frame(minHeight: 16)
        }
        .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
    }

    @ViewBuilder
    private var notices: some View {
        let rows = otherSupplementaryRows
        let attention = setupAttention
        if !rows.isEmpty || attention != nil {
            VStack(spacing: isNotch ? 8 : 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    supplementaryRow(row)
                }
                if let attention {
                    if isNotch {
                        notchSetupStrip(attention)
                    } else {
                        setupAttentionRow(attention)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func supplementaryRow(_ row: MenuSupplementaryRow) -> some View {
        switch row {
        case .holdReleaseFailure(let message):
            HStack(spacing: 8) {
                WarningSymbol()
                Text(message)
                    .font(.system(size: 12))
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("Retry") { model.setEnabled(false) }
                    .buttonStyle(SnoozyButtonStyle(surface: surface))
                    .help("Try to release every sleep hold again")
            }
            .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
            .padding(.vertical, 6)
            .modifier(NoticeRowChrome(surface: surface))

        case .battery(let presentation):
            batteryAttentionLine(presentation)
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(NoticeRowChrome(surface: surface))

        case .update(let version):
            Button {
                model.presentAvailableUpdate(on: .menuBar)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 14, weight: .medium))
                        .frame(width: 14, height: 14)
                        .accessibilityHidden(true)
                    noticeTitle("Update \(version.description) available")
                    Spacer(minLength: 8)
                    noticeAction("Install")
                }
                .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                .modifier(NoticeRowChrome(surface: surface))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func noticeTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: isNotch ? 13 : 12.5, weight: .semibold))
            .lineLimit(1)
    }

    private func noticeAction(_ title: String) -> some View {
        HStack(spacing: 3) {
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .accessibilityHidden(true)
        }
        .foregroundStyle(isNotch ? SnoozyColors.moon : SnoozyColors.button)
    }

    private func setupAttentionRow(_ attention: MenuSetupAttentionPresentation) -> some View {
        Button {
            openSetup(attention)
        } label: {
            HStack(spacing: 8) {
                attentionMark(attention.tone)
                noticeTitle(attention.title)
                Spacer(minLength: 8)
                noticeAction(attention.actionTitle)
            }
            .foregroundStyle(SnoozyColors.ink)
            .modifier(NoticeRowChrome(surface: .menu))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(attention.detail)
        .accessibilityLabel("\(attention.title), \(attention.detail)")
        .accessibilityHint(attention.actionTitle)
    }

    private func notchSetupStrip(_ attention: MenuSetupAttentionPresentation) -> some View {
        HStack(spacing: 8) {
            attentionMark(attention.tone)
            (Text(attention.title).font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
                + Text(" · \(attention.detail)").font(.system(size: 12)).foregroundColor(SnoozyColors.notchDetail))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 8)
            Button(attention.actionTitle) { openSetup(attention) }
                .buttonStyle(SnoozyButtonStyle(kind: .primary, surface: .notch))
        }
        .foregroundStyle(.white)
        .modifier(NoticeRowChrome(surface: .notch, isSetup: true))
    }

    @ViewBuilder
    private func attentionMark(_ tone: MenuSetupAttentionPresentation.Tone) -> some View {
        switch tone {
        case .setup: MoonDot()
        case .attention: WarningSymbol()
        }
    }

    private func openSetup(_ attention: MenuSetupAttentionPresentation) {
        if attention.opensClosedLid {
            model.requestedSettingsPane = .closedLid
        }
        showSettings()
    }

    private var menuAlertsTip: some View {
        VStack(alignment: .trailing, spacing: 7) {
            alertsTipCopy
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                notNowButton
                turnOnButton(.primary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(alertsTipShape.fill(SnoozyColors.inset))
        .overlay(alertsTipShape.strokeBorder(SnoozyColors.edge, lineWidth: 0.5))
        .padding(EdgeInsets(top: 2, leading: 10, bottom: 10, trailing: 10))
    }

    private var notchAlertsTip: some View {
        HStack(spacing: 8) {
            alertsTipCopy
            Spacer(minLength: 0)
            HStack(spacing: 3) {
                notNowButton
                turnOnButton(setupAttention == nil ? .primary : .ghost)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(minHeight: 54)
        .background(alertsTipShape.fill(SnoozyColors.notchTip))
    }

    private var alertsTipCopy: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "bell")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(mutedColor)
                .frame(width: 16, height: 17)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(AlertsTipPolicy.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                    .frame(minHeight: 17)
                Text(AlertsTipPolicy.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(mutedColor)
                    .frame(minHeight: 16)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var alertsTipShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 11, style: .continuous)
    }

    private var notNowButton: some View {
        Button("Not Now") { model.dismissAlertsTip() }
            .buttonStyle(QuietButtonStyle(surface: surface))
    }

    private func turnOnButton(_ kind: SnoozyButtonStyle.Kind) -> some View {
        Button("Turn On") { model.setDesktopAlerts(true) }
            .buttonStyle(SnoozyButtonStyle(kind: kind, surface: surface))
    }

    private func sessionBoard(_ plan: MenuBoardPlan) -> some View {
        let contents = boardContents
        let ambiguousWaits = plan.ambiguousWaitingIDs
        let repeatedNames = plan.repeatedFolderNames
        return ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(plan.rows) { row in
                        Group {
                            if plan.isVacant(row, in: contents) {
                                Color.clear.accessibilityHidden(true)
                            } else {
                                boardRow(
                                    row.content,
                                    contents: contents,
                                    ambiguousWaits: ambiguousWaits,
                                    repeatedNames: repeatedNames
                                )
                            }
                        }
                        .frame(height: row.height)
                        .overlay(alignment: .top) {
                            switch row.divider {
                            case .row: hairline(SnoozyColors.divider).padding(.horizontal, 10)
                            case .quiet: hairline(SnoozyColors.divider).offset(y: -row.gap / 2)
                            case nil: EmptyView()
                            }
                        }
                        .padding(.top, row.gap)
                    }
                }
                .padding(.horizontal, isNotch ? 0 : 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: plan.height)
            .onChange(of: focus) { old, new in
                focusChanged(to: new, scroll: scroll)
                if new == nil, let target = focusTarget(afterRemoving: old?.sessionID) { focus = target }
            }
            .onChange(of: accessibilityFocus) { old, new in
                focusChanged(to: new, scroll: scroll)
                if new == nil, let target = focusTarget(afterRemoving: old?.sessionID) { accessibilityFocus = target }
            }
        }
    }

    @ViewBuilder
    private func boardRow(
        _ content: MenuBoardPlan.Content,
        contents: MenuBoardContents,
        ambiguousWaits: Set<String>,
        repeatedNames: Set<String>
    ) -> some View {
        switch content {
        case .section(let section):
            Text(section.title.uppercased())
                .font(.system(size: 10.5, weight: .bold))
                .tracking(1)
                .foregroundStyle(mutedColor)
                .frame(height: 14)
                .padding(.leading, isNotch ? 2 : 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isNotch ? .topLeading : .leading)
                .accessibilityLabel(section.title)
                .accessibilityAddTraits(.isHeader)

        case .waiting(let item):
            if let session = contents.session(item.id) {
                WaitingSessionRow(
                    item: MenuRepositorySessionPresentation(session: session, shortID: item.shortID),
                    showsShortID: ambiguousWaits.contains(item.id),
                    focus: sessionFocus,
                    actions: sessionActions
                )
            }

        case .folder(let folder):
            SessionFolderRow(
                folder: folder,
                repeatsName: repeatedNames.contains(folder.project),
                contents: contents,
                focus: sessionFocus,
                actions: sessionActions,
                card: card
            )

        case .hold(let id):
            if let hold = contents.hold(id) {
                HoldRowView(hold: hold)
            }
        }
    }

    @ViewBuilder
    private func sessionCard(_ anchors: [String: Anchor<CGRect>]) -> some View {
        GeometryReader { proxy in
            if let id = card.selectedID, let anchor = anchors[id],
               let session = boardContents.session(id),
               let slot = boardPlan?.slot(id) {
                let placement = cardPlacement(button: proxy[anchor], in: proxy.size, session: session, slot: slot)
                SessionCardView(
                    session: session,
                    shortID: slot.shortID,
                    placement: placement,
                    isStopFocused: focus == .stopTracking(id),
                    actions: sessionActions,
                    onHover: { isOnCard in card.update { $0.pointerOnCard(isOnCard) } }
                )
                .offset(x: placement.frame.minX, y: placement.frame.minY)
                .onChange(of: placement, initial: true) { card.update { $0.cardFrame = placement.frame } }
            }
        }
    }

    private func cardPlacement(
        button: CGRect,
        in size: CGSize,
        session: MenuSessionPresentation,
        slot: SessionButtonSlot
    ) -> SessionCardPlacement {
        SessionCardPlacement(
            button: button,
            surface: surface,
            contentSize: size,
            height: SessionCardView.height(for: session, on: surface),
            prefersAbove: boardPlan?.hasLine(below: slot.id) ?? false
        )
    }

    private var boardContents: MenuBoardContents {
        MenuBoardContents(sessions: model.sessions, idle: model.idleSessions, holds: model.holdRows)
    }

    private var boardPlan: MenuBoardPlan? {
        openPlan ?? (model.hasLoadedSessionSnapshot ? makeBoardPlan() : nil)
    }

    private func makeBoardPlan() -> MenuBoardPlan {
        MenuBoardPlan(
            items: MenuBoardLayoutPolicy.items(
                waiting: model.sessions.filter(\.isWaiting),
                groups: model.sessionGroups,
                idle: model.idleSessions,
                holds: model.holdRows,
                order: model.sessionOrder
            ),
            surface: surface,
            measure: SessionTextMeasure.width
        )
    }

    private func surfaceOpened() {
        guard openPlan == nil, model.hasLoadedSessionSnapshot else { return }
        let plan = makeBoardPlan()
        openPlan = plan
#if DEBUG
        if let id = DesignPreviewSession.selectedID(in: plan) { card.update { $0.showDetails(id) } }
#endif
    }

    private func surfaceClosed() {
        openPlan = nil
        card.update { $0.dismiss() }
    }

    private var sessionFocus: SessionFocus {
        SessionFocus(keyboard: $focus, accessibility: $accessibilityFocus)
    }

    private var sessionActions: SessionActions {
        SessionActions(
            open: { open($0) },
            showDetails: { session in card.update { $0.showDetails(session.id) } },
            stopTracking: { stopTracking($0) }
        )
    }

    private func focusChanged(to new: MenuFocus?, scroll: ScrollViewProxy) {
        let slot = new?.sessionID.flatMap { boardPlan?.slot($0) }
        if let id = new?.sessionID { scroll.scrollTo(MenuFocus.open(id)) }
        card.update { $0.focusChanged(to: new, showsCard: slot != nil) }
    }

    private func focusTarget(afterRemoving id: String?) -> MenuFocus? {
        id.flatMap { boardPlan?.focusTarget(afterRemoving: $0, in: boardContents) }
    }

    private func boardContentsChanged() {
        let contents = boardContents
        card.update { $0.sessionsChanged { contents.session($0) != nil } }
        if let target = focusTarget(afterRemoving: focus?.sessionID) { focus = target }
        if let target = focusTarget(afterRemoving: accessibilityFocus?.sessionID) { accessibilityFocus = target }
    }

    private func open(_ session: MenuSessionPresentation) {
        guard let pid = SessionActivationPolicy.agentPID(for: session, in: model.sessions + model.idleSessions)
        else { return }
        card.update { $0.dismiss() }
        model.bringSessionForward(agentPID: pid)
        dismissSurface?()
    }

    private func stopTracking(_ session: MenuSessionPresentation) {
        card.update { $0.dismiss() }
        model.stopTrackingSession(id: session.id, toolID: session.toolID)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            menuCommand("Settings…", systemImage: "gearshape", shortcut: "⌘,") { showSettings() }
                .keyboardShortcut(",")
                .menuFocus(sessionFocus, .settings)
            menuCommand("Quit Snoozy", systemImage: "power", shortcut: "⌘Q") { model.cleanQuit() }
                .keyboardShortcut("q")
        }
        .padding(.horizontal, 8)
        .padding(.top, 5)
        .padding(.bottom, 7)
        .overlay(alignment: .top) { hairline(SnoozyColors.edge) }
    }

    private var notchFooter: some View {
        let status = closedLidStatus
        return HStack(spacing: 18) {
            HStack(spacing: 7) {
                closedLidMark(status.tone)
                Text(status.text)
                    .font(.system(size: 12))
                    .foregroundStyle(SnoozyColors.notchMuted)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            notchCommand("Settings", systemImage: "gearshape") { showSettings() }
                .keyboardShortcut(",")
                .menuFocus(sessionFocus, .settings)
            notchCommand("Quit", systemImage: "power") { model.cleanQuit() }
                .keyboardShortcut("q")
        }
        .padding(.top, 11)
        .overlay(alignment: .top) { SnoozyColors.notchRule.frame(height: 1) }
    }

    private func notchCommand(
        _ title: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 13))
                    .frame(width: 14, height: 14)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: 12.5))
            }
            .foregroundStyle(.white)
            .frame(height: 26)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var closedLidStatus: NotchClosedLidStatus {
        NotchClosedLidStatus.resolve(
            closedLidEnabled: model.keepWorkingWithLidClosed,
            recoveryState: model.daemonRecoveryState,
            reconnectPending: model.daemonReconnectGrace.isPending
        )
    }

    @ViewBuilder
    private func closedLidMark(_ tone: NotchClosedLidStatus.Tone) -> some View {
        switch tone {
        case .ready: StatusDot(color: SnoozyColors.connected)
        case .setup: MoonDot()
        case .attention: WarningSymbol().foregroundStyle(.white)
        case .off: StatusDot(color: SnoozyColors.quietGrey)
        }
    }

    private func menuCommand(
        _ title: String,
        systemImage: String,
        shortcut: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(SnoozyColors.tertiaryText)
                    .frame(width: 15, height: 15)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: 13))
                    .foregroundStyle(SnoozyColors.ink)
                Spacer(minLength: 12)
                Text(shortcut)
                    .font(.system(size: 12))
                    .foregroundStyle(SnoozyColors.tertiaryText)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popoverHoverHighlight()
    }

    private var batteryPresentation: MenuBatteryPresentation? {
        MenuBatteryPresentationPolicy.resolve(
            power: model.currentPower,
            batteryFloor: Int(model.batteryFloor),
            releaseConstraint: model.releaseConstraint
        )
    }

    private var otherSupplementaryRows: [MenuSupplementaryRow] {
        MenuSupplementaryRowPolicy.rows(
            holdReleaseFailure: model.holdReleaseFailure,
            availableVersion: model.availableUpdate?.version
        )
    }

    private var setupAttention: MenuSetupAttentionPresentation? {
        MenuSetupAttentionPolicy.presentation(for: MenuSetupAttentionInput(
            hasUpdateResult: model.updateCompletionReport != nil,
            closedLidNeedsAttention: model.daemonNeedsSetupAttention,
            closedLidNeedsRepair: ClosedLidSetupAttentionPolicy.needsRepair(
                recoveryState: model.daemonRecoveryState
            ),
            closedLidAwaitsApproval: MenuSetupAttentionPolicy.awaitsApproval(model.daemonRecoveryState),
            connectedAgentCount: model.agentHooks.filter {
                $0.state == .connected && $0.disposition == .managed
            }.count
        ))
    }

    private var updateConfirmationTitle: String {
        guard case .available(let release) = model.updateState else {
            return "Install Snoozy update?"
        }
        return "Install Snoozy \(release.version)?"
    }

    private var updateConfirmationMessage: String {
        "Snoozy will download and verify the signed update, briefly quit, safely transition its closed-lid service if present, and relaunch. Your settings and session records stay in place."
    }

    private var updateConfirmationBinding: Binding<Bool> {
        Binding(
            get: {
                guard model.updateConfirmationSurface == .menuBar,
                      case .available = model.updateState
                else { return false }
                return true
            },
            set: { presented in
                if !presented && !model.updateInProgress {
                    model.cancelUpdate(from: .menuBar)
                }
            }
        )
    }

    private func showSettings() {
        openSettings()
        NSApp.activate(ignoringOtherApps: true)
        dismissSurface?()
    }
}

private func hairline(_ color: Color) -> some View {
    color.frame(height: 0.5)
}

private struct NoticeRowChrome: ViewModifier {
    let surface: MenuSurface
    var isSetup = false

    func body(content: Content) -> some View {
        if surface == .notch {
            let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
            content
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(shape.fill(isSetup ? SnoozyColors.notchSetupFill : SnoozyColors.notchRow))
                .overlay {
                    if isSetup {
                        shape.strokeBorder(SnoozyColors.notchSetupEdge, lineWidth: 0.5)
                    }
                }
        } else {
            content
                .frame(minHeight: 36)
                .overlay(alignment: .top) { hairline(SnoozyColors.edge) }
                .padding(.horizontal, 16)
        }
    }
}

private struct HoldRowView: View {
    let hold: MenuHoldPresentation
    @Environment(\.menuSurface) private var surface

    private var isNotch: Bool { surface == .notch }

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 10) {
                AgentLogoWell(toolID: "", side: 32)
                VStack(alignment: .leading, spacing: 0) {
                    Text(hold.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(height: 18)
                    HStack(spacing: 5) {
                        StatusDot(color: SnoozyColors.connected, size: 6)
                        Text(hold.subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText)
                            .lineLimit(1)
                    }
                    .frame(height: 17)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(hold.elapsedText)
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(isNotch ? SnoozyColors.notchFaint : SnoozyColors.tertiaryText)
                .lineLimit(1)
                .help("Holding for \(hold.elapsedText)")
        }
        .padding(.horizontal, isNotch ? 12 : 10)
        .frame(height: MenuBoardMetrics.rowHeight)
        .background {
            if isNotch {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(SnoozyColors.notchRow)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(hold.title), \(hold.subtitle), active for \(hold.elapsedTime.spoken)")
    }
}

private func previewSession(
    id: String,
    tool: String,
    state: SessionState = .working,
    cwd: String,
    updatedAt: Date,
    activeTime: TimeInterval = 300,
    pid: Int32? = nil
) -> SessionRecord {
    SessionRecord(
        id: id,
        tool: tool,
        state: state,
        detail: state == .working ? "running-command" : nil,
        cwd: cwd,
        pid: pid,
        updatedAt: updatedAt,
        lastEvent: state == .working ? "PreToolUse" : "Stop",
        startedAt: updatedAt.addingTimeInterval(-activeTime),
        accumulatedWorkingTime: activeTime
    )
}

#Preview("Zero visible — stored Idle") {
    let now = Date()
    MenuBarContentView()
        .environmentObject(LetItBrewAppModel.preview(sessions: [
            previewSession(
                id: "stored-idle", tool: "claude", state: .idle,
                cwd: "/Projects/idle", updatedAt: now.addingTimeInterval(-30)
            ),
        ], now: now))
}

#Preview("Hold running beside an agent") {
    let now = Date()
    MenuBarContentView()
        .environmentObject(LetItBrewAppModel.preview(
            sessions: [
                previewSession(
                    id: "codex-flat", tool: "codex",
                    cwd: "/Projects/snoozy", updatedAt: now.addingTimeInterval(-5)
                ),
            ],
            holds: [
                HoldRecord(pid: 4_182, label: "npm run build",
                           startedAt: now.addingTimeInterval(-1_520)),
            ],
            now: now
        ))
}

#Preview("One flat Codex session") {
    let now = Date()
    MenuBarContentView()
        .environmentObject(LetItBrewAppModel.preview(sessions: [
            previewSession(
                id: "codex-flat", tool: "codex",
                cwd: "/Projects/snoozy", updatedAt: now.addingTimeInterval(-5)
            ),
        ], now: now))
}

#Preview("Six sessions in one folder — two lines") {
    let now = Date()
    MenuBarContentView()
        .environmentObject(LetItBrewAppModel.preview(sessions: (0..<6).map { index in
            previewSession(
                id: "shared-100\(index)",
                tool: index.isMultiple(of: 2) ? "codex" : "claude",
                cwd: "/Projects/shared",
                updatedAt: now.addingTimeInterval(TimeInterval(-index)),
                activeTime: TimeInterval(300 + index * 60),
                pid: ProcessInfo.processInfo.processIdentifier
            )
        }, now: now))
}

#Preview("Long names, no known process — dark") {
    let now = Date()
    MenuBarContentView()
        .environmentObject(LetItBrewAppModel.preview(sessions: [
            previewSession(
                id: "long-7f3a", tool: "copilot",
                cwd: "/Projects/a-very-long-folder-name-for-one-project", updatedAt: now, activeTime: 37_260
            ),
            previewSession(
                id: "long-c5b0", tool: "an agent with a long name of its own", state: .waiting,
                cwd: "/Projects/a-very-long-folder-name-for-one-project", updatedAt: now.addingTimeInterval(-1)
            ),
        ], now: now))
        .preferredColorScheme(.dark)
}

#Preview("Same folder name — separate full paths") {
    let now = Date()
    MenuBarContentView()
        .environmentObject(LetItBrewAppModel.preview(sessions: [
            previewSession(
                id: "projects-app", tool: "codex",
                cwd: "/Projects/app", updatedAt: now
            ),
            previewSession(
                id: "archive-app", tool: "claude",
                cwd: "/Archive/app", updatedAt: now.addingTimeInterval(-1)
            ),
        ], now: now))
}
