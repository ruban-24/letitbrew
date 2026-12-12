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
    let isEnabled: Bool
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .background(
                isEnabled && isHovered ? Color.primary.opacity(0.08) : .clear,
                in: RoundedRectangle(cornerRadius: 6)
            )
            .onHover { isHovered = $0 }
    }
}

private extension View {
    func popoverHoverHighlight(_ isEnabled: Bool = true) -> some View {
        modifier(PopoverHoverHighlight(isEnabled: isEnabled))
    }

    @ViewBuilder
    func accessibilityOpenAction(_ open: (() -> Void)?) -> some View {
        if let open {
            accessibilityAction(.default, open)
        } else {
            self
        }
    }
}

private typealias RowMetrics = MenuActivityViewportMetrics

struct MenuBarContentView: View {
    private static let menuWidth: CGFloat = 380
    var surface: MenuSurface = .menu
    @EnvironmentObject private var model: LetItBrewAppModel
    @Environment(\.openSettings) private var openSettings
    @Environment(\.dismissMenuSurface) private var dismissSurface
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expandedRepositoryID: String?
    @State private var initializedExpansion = false
    @State private var hoveredFolderRows: [MenuRepositoryLayoutItem.ID: String] = [:]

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
        .onAppear {
            updateExpansionState()
        }
        .onDisappear {
            expandedRepositoryID = nil
            initializedExpansion = false
            hoveredFolderRows = [:]
            model.cancelUpdate(from: .menuBar)
        }
        .onChange(of: model.hasLoadedSessionSnapshot) {
            updateExpansionState()
        }
        .onChange(of: repositoryStructure) {
            updateExpansionState()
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
            hasWaiting: hasWaiting
        )
    }

    private var hasWaiting: Bool { model.sessions.contains(where: \.isWaiting) }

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
            if !boardItems.isEmpty {
                if isNotch {
                    sessionBoard
                } else {
                    sessionBoard
                        .padding(.vertical, 4)
                        .overlay(alignment: hasWaiting ? .bottom : .top) {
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

    private func hairline(_ color: Color) -> some View {
        color.frame(height: 0.5)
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
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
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
                Button("Turn On") { model.setDesktopAlerts(true) }
                    .buttonStyle(SnoozyButtonStyle(kind: .primary, surface: .menu))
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
                Button("Turn On") { model.setDesktopAlerts(true) }
                    .buttonStyle(SnoozyButtonStyle(
                        kind: setupAttention == nil ? .primary : .ghost,
                        surface: .notch
                    ))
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

    private var sessionBoard: some View {
        let items = boardItems
        return ScrollView {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    Group {
                        switch item {
                        case .section(let section):
                            Color.clear
                                .frame(height: RowMetrics.sectionHeaderHeight)
                                .accessibilityElement()
                                .accessibilityLabel(section.title)
                                .accessibilityAddTraits(.isHeader)

                        case .header(let group):
                            RepositoryGroupRowView(
                                group: group,
                                isExpanded: expandedRepositoryID == group.id,
                                highlightsOnHover: expandedRepositoryID != group.id,
                                onToggle: { toggle(group.id) }
                            )

                        case .session(let session, _, _):
                            SessionRowView(
                                session: session.session,
                                isGrouped: item.isGroupedSession,
                                shortID: item.shortSessionID,
                                onOpen: session.session.agentPID.map { pid in
                                    {
                                        model.bringSessionForward(agentPID: pid)
                                        dismissSurface?()
                                    }
                                },
                                onStopTracking: { stopTracking(session.session) }
                            )

                        case .hold(let hold):
                            HoldRowView(hold: hold)
                        }
                    }
                    .background { folderGroupBackground(at: index, in: items) }
                    .overlay(alignment: .top) {
                        if MenuBoardSurfacePolicy.showsDivider(before: index, in: items, on: surface) {
                            hairline(SnoozyColors.divider)
                                .padding(.leading, 52)
                                .padding(.trailing, 10)
                        }
                    }
                    .onHover { hovering in
                        if hovering, let folder = expandedFolderID(of: item) {
                            hoveredFolderRows[item.id] = folder
                        } else {
                            hoveredFolderRows[item.id] = nil
                        }
                    }
                    .padding(.top, MenuBoardSurfacePolicy.gap(before: index, in: items, on: surface))
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(.horizontal, isNotch ? 0 : 8)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: MenuBoardSurfacePolicy.height(for: items, on: surface))
        .onChange(of: items) { _, current in
            hoveredFolderRows = hoveredFolderRows.filter { id, folder in
                current.contains { $0.id == id && expandedFolderID(of: $0) == folder }
            }
        }
    }

    private func expandedFolderID(of item: MenuRepositoryLayoutItem) -> String? {
        switch item {
        case .header(let group):
            expandedRepositoryID == group.id ? group.id : nil
        case .session(let session, _, _):
            item.isGroupedSession ? session.session.repositoryID : nil
        case .section, .hold:
            nil
        }
    }

    @ViewBuilder
    private func folderGroupBackground(
        at index: Int,
        in items: [MenuRepositoryLayoutItem]
    ) -> some View {
        let item = items[index]
        if let folder = expandedFolderID(of: item) {
            let isTop = if case .header = item { true } else { false }
            let isBottom = index + 1 == items.count || !items[index + 1].isGroupedSession
            let isHovered = hoveredFolderRows.values.contains(folder)
            UnevenRoundedRectangle(
                topLeadingRadius: isTop ? 8 : 0,
                bottomLeadingRadius: isBottom ? 8 : 0,
                bottomTrailingRadius: isBottom ? 8 : 0,
                topTrailingRadius: isTop ? 8 : 0
            )
            .fill(Color.primary.opacity(isHovered ? 0.1 : 0.05))
        }
    }

    private var boardItems: [MenuRepositoryLayoutItem] {
        let items = MenuBoardLayoutPolicy.items(
            waiting: model.sessions.filter(\.isWaiting),
            groups: model.sessionGroups,
            holds: model.holdRows,
            expandedRepositoryID: expandedRepositoryID
        )
        return MenuBoardSurfacePolicy.items(items, on: surface)
    }

    private var repositoryStructure: [String] {
        model.sessionGroups.map { "\($0.id)\u{1F}\($0.sessions.count)" }
    }

    private func updateExpansionState() {
        let state = MenuRepositoryExpansionPolicy.updatedState(
            current: MenuRepositoryExpansionState(
                expandedRepositoryID: expandedRepositoryID,
                initialized: initializedExpansion
            ),
            hasLoadedSnapshot: model.hasLoadedSessionSnapshot,
            groups: model.sessionGroups
        )
        expandedRepositoryID = state.expandedRepositoryID
        initializedExpansion = state.initialized
    }

    private func toggle(_ repositoryID: String) {
        withAnimation(reduceMotion ? nil : .snappy) {
            expandedRepositoryID = MenuRepositoryExpansionPolicy.toggle(
                current: expandedRepositoryID,
                requested: repositoryID
            )
        }
    }

    private func stopTracking(_ session: MenuSessionPresentation) {
        model.stopTrackingSession(id: session.id, toolID: session.toolID)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            menuCommand("Settings…", systemImage: "gearshape", shortcut: "⌘,") { showSettings() }
                .keyboardShortcut(",")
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
                .overlay(alignment: .top) {
                    SnoozyColors.edge.frame(height: 0.5)
                }
                .padding(.horizontal, 16)
        }
    }
}

private struct RepositoryGroupRowView: View {
    let group: MenuRepositoryPresentation
    let isExpanded: Bool
    let highlightsOnHover: Bool
    let onToggle: () -> Void
    @Environment(\.menuSurface) private var surface

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 10) {
                Image(systemName: "folder")
                    .foregroundStyle(surface == .notch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText)
                    .frame(width: 20)
                    .accessibilityHidden(true)

                Text(group.project)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(surface == .notch ? Color.white : SnoozyColors.ink)
                    .lineLimit(1)

                Spacer(minLength: 8)

                if !isExpanded {
                    HStack(spacing: 3) {
                        ForEach(agentIDs, id: \.self) { toolID in
                            AgentLogoWell(toolID: toolID, side: 20)
                        }
                    }
                }

                Text(group.sessionCountText)
                    .font(.system(size: 12))
                    .foregroundStyle(surface == .notch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(surface == .notch ? SnoozyColors.notchFaint : SnoozyColors.tertiaryText)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 12)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, surface == .notch ? 12 : 10)
            .frame(height: RowMetrics.repositoryHeaderHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popoverHoverHighlight(highlightsOnHover)
        .background {
            if surface == .notch, !isExpanded {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(SnoozyColors.notchRow)
            }
        }
        .accessibilityLabel(
            "\(group.project) folder at \(group.id), \(group.sessionCountText), \(group.summaryText), \(isExpanded ? "expanded" : "collapsed")"
        )
        .accessibilityHint(isExpanded ? "Collapse sessions" : "Expand sessions")
    }

    private var agentIDs: [String] {
        var seen: Set<String> = []
        return group.sessions.map(\.session.toolID).filter { seen.insert($0).inserted }
    }
}

private struct SessionRowView: View {
    let session: MenuSessionPresentation
    let isGrouped: Bool
    let shortID: String?
    let onOpen: (() -> Void)?
    let onStopTracking: () -> Void
    @Environment(\.menuSurface) private var surface
    @State private var isHovered = false

    private var isNotch: Bool { surface == .notch }

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if let onOpen {
                    Button(action: onOpen) {
                        summary
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Show this session's app")
                } else {
                    summary
                }
            }

            ZStack(alignment: .trailing) {
                activeTime
                    .opacity(isHovered ? 0 : 1)
                Button(action: onStopTracking) {
                    Image(systemName: "eye.slash")
                        .foregroundStyle(isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText)
                        .frame(width: 24, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Stop watching this session")
                .opacity(isHovered ? 1 : 0)
                .allowsHitTesting(isHovered)
                .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, isNotch ? 12 : 10)
        .frame(height: isGrouped ? RowMetrics.groupedSessionHeight : RowMetrics.sessionHeight)
        .background { rowBackground }
        .onHover { isHovered = $0 }
        .contextMenu {
            if let onOpen {
                Button("Show Session’s App", action: onOpen)
            }
            Button("Stop Watching", action: onStopTracking)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(onOpen == nil ? [] : .isButton)
        .accessibilityHint(onOpen == nil ? "" : "Shows the app running this session")
        .accessibilityOpenAction(onOpen)
        .accessibilityAction(named: "Stop Watching", onStopTracking)
    }

    @ViewBuilder
    private var rowBackground: some View {
        let hoverLift = isHovered && onOpen != nil
        let shape = RoundedRectangle(cornerRadius: isNotch ? 12 : 10, style: .continuous)
        if session.isWaiting {
            shape
                .fill(SnoozyColors.needsYouFill)
                .overlay(shape.fill(Color.primary.opacity(hoverLift ? 0.05 : 0)))
                .overlay(shape.strokeBorder(SnoozyColors.needsYouStroke, lineWidth: 0.5))
        } else if isNotch, !isGrouped {
            shape.fill(hoverLift ? Color.white.opacity(0.11) : SnoozyColors.notchRow)
        } else if hoverLift {
            shape.fill(Color.primary.opacity(0.08))
        }
    }

    private var summary: some View {
        HStack(spacing: 10) {
            AgentLogoWell(toolID: session.toolID, side: isGrouped ? 26 : 32)
            VStack(alignment: .leading, spacing: 0) {
                Text(isGrouped ? session.toolName : session.project)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                    .lineLimit(1)
                    .frame(height: 18)
                HStack(spacing: 5) {
                    StatusDot(color: dotColor, size: 6)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(subtitleColor)
                        .lineLimit(1)
                        .contentTransition(.opacity)
                }
                .frame(height: 17)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var subtitle: String {
        let isMonitoringState = session.isMonitoring || (!session.isWorking && !session.isWaiting)
        return isGrouped || isMonitoringState
            ? session.stateText
            : "\(session.toolName) · \(session.stateText)"
    }

    private var dotColor: Color {
        if session.isWaiting { return SnoozyColors.orange }
        return session.isWorking ? SnoozyColors.connected : SnoozyColors.quietGrey
    }

    private var subtitleColor: Color {
        if session.isWaiting { return SnoozyColors.needsYouText }
        return isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText
    }

    private var activeTime: some View {
        Text(session.activeTimeText)
            .font(.system(size: 12).monospacedDigit())
            .foregroundStyle(isNotch ? SnoozyColors.notchFaint : SnoozyColors.tertiaryText)
            .lineLimit(1)
            .help("Active for \(session.activeTimeText)")
    }

    private var accessibilityLabel: String {
        if let shortID {
            return "\(session.toolName), folder \(session.repositoryID), session \(shortID), \(session.accessibilityState), accumulated active time \(session.activeTimeText)"
        }
        return "\(session.toolName), folder \(session.repositoryID), single session, \(session.accessibilityState), accumulated active time \(session.activeTimeText)"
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
        .frame(height: RowMetrics.sessionHeight)
        .background {
            if isNotch {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(SnoozyColors.notchRow)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(hold.title), \(hold.subtitle), active for \(hold.elapsedText)")
    }
}

private func previewSession(
    id: String,
    tool: String,
    state: SessionState = .working,
    cwd: String,
    updatedAt: Date,
    activeTime: TimeInterval = 300
) -> SessionRecord {
    SessionRecord(
        id: id,
        tool: tool,
        state: state,
        detail: state == .working ? "running-command" : nil,
        cwd: cwd,
        pid: nil,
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

#Preview("Five mixed sessions — four-row window") {
    let now = Date()
    MenuBarContentView()
        .environmentObject(LetItBrewAppModel.preview(sessions: (0..<5).map { index in
            previewSession(
                id: "shared-\(index)",
                tool: index.isMultiple(of: 2) ? "codex" : "claude",
                cwd: "/Projects/shared",
                updatedAt: now.addingTimeInterval(TimeInterval(-index))
            )
        }, now: now))
}

#Preview("Two multi-session folders — newest expands") {
    let now = Date()
    MenuBarContentView()
        .environmentObject(LetItBrewAppModel.preview(sessions: [
            previewSession(
                id: "newest-codex", tool: "codex",
                cwd: "/Projects/newest", updatedAt: now
            ),
            previewSession(
                id: "newest-claude", tool: "claude",
                cwd: "/Projects/newest", updatedAt: now.addingTimeInterval(-1)
            ),
            previewSession(
                id: "older-codex", tool: "codex",
                cwd: "/Projects/older", updatedAt: now.addingTimeInterval(-20)
            ),
            previewSession(
                id: "older-claude", tool: "claude",
                cwd: "/Projects/older", updatedAt: now.addingTimeInterval(-21)
            ),
        ], now: now))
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
