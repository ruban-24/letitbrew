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

private struct MenuCard: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: 9)
        content
            .background(Color.white.opacity(isDark ? 0.07 : 0.78), in: shape)
            .overlay(shape.strokeBorder(isDark ? Color.white.opacity(0.09) : Color.primary.opacity(0.1)))
            .shadow(color: .black.opacity(isDark ? 0 : 0.05), radius: 1, y: 1)
            .padding(.horizontal, 4)
    }
}

private extension View {
    func menuCard() -> some View {
        modifier(MenuCard())
    }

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
    var surface: MenuSurface = .menu
    @EnvironmentObject private var model: LetItBrewAppModel
    @Environment(\.openSettings) private var openSettings
    @Environment(\.dismissMenuSurface) private var dismissSurface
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
    }

    private var isNotch: Bool { surface == .notch }

    private var ordinaryContent: some View {
        VStack(spacing: isNotch ? 14 : 0) {
            ForEach(sections, id: \.self) { section in
                sectionView(section)
            }
        }
        .padding(.bottom, isNotch ? 0 : 6)
        .frame(width: isNotch ? nil : 360)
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
            hasWaiting: model.sessions.contains(where: \.isWaiting)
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
                .padding(.horizontal, isNotch ? 0 : 14)
                .padding(.top, isNotch ? 0 : 10)
                .padding(.bottom, isNotch ? 0 : 10)
        case .notices:
            notices
        case .board:
            if !boardItems.isEmpty {
                sessionBoard
                    .padding(.vertical, isNotch ? 0 : 4)
            }
        case .footer:
            VStack(spacing: isNotch ? 12 : 0) {
                Rectangle()
                    .fill(isNotch ? Color.white.opacity(0.1) : SnoozyColors.menuLine)
                    .frame(height: 1)
                    .padding(.vertical, isNotch ? 0 : 4)
                if isNotch {
                    notchFooter
                } else {
                    footer
                        .padding(.horizontal, 6)
                }
            }
        }
    }

    private var uninstallRecovery: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Uninstall needs attention", systemImage: "exclamationmark.circle.fill")
                .font(.headline)
                .foregroundStyle(SnoozyColors.orange)
            Text("Cleanup still needs your attention. Open the instructions to finish and quit Snoozy.")
                .font(.callout)
                .foregroundStyle(isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText)
            Button("Show Cleanup Instructions") { showSettings() }
                .buttonStyle(.borderedProminent)
        }
        .padding(isNotch ? 0 : 16)
        .frame(width: isNotch ? nil : 360, alignment: .leading)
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
                manualSessionDetail: model.manualSessionHeaderDetail
            ),
            formatTime: { $0.formatted(date: .omitted, time: .shortened) }
        )
    }

    private var menuHeader: some View {
        let header = header
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    eyebrow(header, color: SnoozyColors.secondaryText)
                    headline(header, timeColor: SnoozyColors.menuTime, textColor: SnoozyColors.ink)
                    if let detail = header.detail {
                        detailLine(header, text: detail, color: SnoozyColors.secondaryText)
                            .padding(.top, 4)
                    }
                    if let attention = batteryAttention {
                        batteryAttentionLine(attention)
                            .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                enabledSwitch
                    .tint(SnoozyColors.navy)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
        .background(LinearGradient(
            colors: [SnoozyColors.menuHeaderTop, SnoozyColors.menuHeaderBottom],
            startPoint: .top,
            endPoint: .bottom
        ))
        .overlay(alignment: .bottom) {
            Rectangle().fill(SnoozyColors.menuLine).frame(height: 0.5)
        }
    }

    private var notchHeader: some View {
        let header = header
        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                eyebrow(header, color: SnoozyColors.notchMuted)
                if case .awakeFor = header.headline {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        headline(header, timeColor: SnoozyColors.moon, textColor: .white)
                        if let detail = header.notchDetail {
                            notchDetailText(header, text: detail)
                        }
                    }
                } else {
                    headline(header, timeColor: SnoozyColors.moon, textColor: .white)
                    if let detail = header.notchDetail {
                        notchDetailText(header, text: detail)
                            .padding(.top, 2)
                    }
                }
                if let attention = batteryAttention {
                    batteryAttentionLine(attention)
                        .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            enabledSwitch
                .padding(.top, 4)
        }
    }

    private func eyebrow(_ header: MenuHeaderPresentation, color: Color) -> some View {
        HStack(spacing: 8) {
            if case .awakeFor = header.headline {
                Circle()
                    .fill(SnoozyColors.moon)
                    .frame(width: 8, height: 8)
                    .background(Circle().fill(SnoozyColors.moon.opacity(0.35)).padding(-2))
                    .accessibilityHidden(true)
            }
            Text(header.eyebrow)
                .font(.system(size: isNotch ? 11.5 : 11, weight: .semibold))
                .tracking(isNotch ? 0.46 : 0.55)
                .foregroundStyle(color)
        }
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func headline(_ header: MenuHeaderPresentation, timeColor: Color, textColor: Color) -> some View {
        switch header.headline {
        case .awakeFor(let since):
            AwakeDurationText(since: since)
                .font(.system(size: 34, weight: .heavy))
                .tracking(-0.68)
                .foregroundStyle(timeColor)
                .lineLimit(1)
                .accessibilityLabel(Text("Awake for \(AwakeStretch.format(Date().timeIntervalSince(since)))"))
        case .text(let title):
            Text(title)
                .font(.system(size: 24, weight: .heavy))
                .foregroundStyle(textColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.top, 2)
        }
    }

    private func detailLine(_ header: MenuHeaderPresentation, text: String, color: Color) -> some View {
        HStack(spacing: 8) {
            if header.needsYou {
                StatusDot(color: SnoozyColors.orange)
            } else if !header.agentToolIDs.isEmpty {
                AgentLogoStack(toolIDs: header.agentToolIDs)
            }
            Text(text)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            if showsBattery(header) {
                batteryLevel
                    .fixedSize()
            }
        }
        .font(.system(size: 12.5))
        .foregroundStyle(color)
    }

    private func notchDetailText(_ header: MenuHeaderPresentation, text: String) -> some View {
        HStack(spacing: 6) {
            if header.needsYou {
                StatusDot(color: SnoozyColors.orange)
            }
            Text(showsBattery(header) ? "\(text) · \(model.currentPower.batteryPercent)%" : text)
                .lineLimit(1)
        }
        .font(.system(size: 12.5))
        .foregroundStyle(SnoozyColors.notchMuted)
        .help(batteryPresentation?.text ?? "")
    }

    private func showsBattery(_ header: MenuHeaderPresentation) -> Bool {
        guard model.currentPower.onBattery else { return false }
        if case .awakeFor = header.headline { return true }
        return model.presentationState == .awake
    }

    private var batteryLevel: some View {
        HStack(spacing: 4) {
            Text("·")
            Image(systemName: MenuBatteryIconPolicy.systemImageName(percent: model.currentPower.batteryPercent))
                .accessibilityHidden(true)
            Text("\(model.currentPower.batteryPercent)%")
                .monospacedDigit()
        }
        .help(batteryPresentation?.text ?? "")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Battery \(model.currentPower.batteryPercent)%")
    }

    @ViewBuilder
    private var enabledSwitch: some View {
        let toggle = Toggle("Snoozy enabled", isOn: Binding(
            get: { model.isEnabled },
            set: { model.setEnabled($0) }
        ))
        .labelsHidden()
        .accessibilityHint("Controls whether working agents may keep this Mac awake")
        if isNotch {
            toggle.toggleStyle(NotchSwitchStyle())
        } else {
            toggle.toggleStyle(.switch).controlSize(.small)
        }
    }

    private var batteryAttention: MenuBatteryPresentation? {
        batteryPresentation.flatMap { $0.isAttention ? $0 : nil }
    }

    private func batteryAttentionLine(_ presentation: MenuBatteryPresentation) -> some View {
        Label {
            Text(presentation.text)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
                .accessibilityHidden(true)
        }
        .font(.system(size: 12))
        .foregroundStyle(SnoozyColors.orange)
    }

    @ViewBuilder
    private var notices: some View {
        let rows = otherSupplementaryRows
        let attention = setupAttention
        if !rows.isEmpty || attention != nil || model.showsAlertsTip {
            VStack(spacing: isNotch ? 8 : 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    supplementaryRow(row)
                }
                if let attention {
                    if isNotch {
                        notchSetupCard(attention)
                    } else {
                        setupAttentionRow(attention)
                    }
                }
                if model.showsAlertsTip {
                    alertsTip
                        .padding(.horizontal, isNotch ? 0 : 6)
                        .padding(.vertical, isNotch ? 0 : 6)
                }
            }
        }
    }

    @ViewBuilder
    private func supplementaryRow(_ row: MenuSupplementaryRow) -> some View {
        switch row {
        case .holdReleaseFailure(let message):
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(SnoozyColors.orange)
                    .accessibilityHidden(true)

                Text(message)
                    .font(.system(size: 12.5))
                    .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)

                Button("Retry") { model.setEnabled(false) }
                    .buttonStyle(DurationChipStyle(surface: surface))
                    .help("Try to release every sleep hold again")
            }
            .padding(10)
            .noticeCard(isNotch)

        case .battery(let presentation):
            batteryAttentionLine(presentation)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, isNotch ? 0 : 14)

        case .update(let version):
            Button {
                model.presentAvailableUpdate(on: .menuBar)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.down.circle.fill")
                        .foregroundStyle(isNotch ? SnoozyColors.moon : SnoozyColors.navy)
                        .accessibilityHidden(true)
                    Text("Update \(version.description) available")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                    Spacer(minLength: 8)
                    Text("Install ›")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isNotch ? SnoozyColors.moon : SnoozyColors.navy)
                }
                .padding(.horizontal, isNotch ? 12 : 14)
                .frame(height: isNotch ? 40 : 38)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .modifier(NoticeRowChrome(isNotch: isNotch))
        }
    }

    private func setupAttentionRow(_ attention: MenuSetupAttentionPresentation) -> some View {
        Button {
            openSetup(attention)
        } label: {
            HStack(spacing: 10) {
                StatusDot(color: tone(attention.tone))
                Text(attention.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SnoozyColors.ink)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text("\(attention.actionTitle) ›")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SnoozyColors.navy)
            }
            .padding(.horizontal, 14)
            .frame(height: 38)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(NoticeRowChrome(isNotch: false))
        .help(attention.detail)
        .accessibilityLabel("\(attention.title), \(attention.detail)")
        .accessibilityHint(attention.actionTitle)
    }

    private func notchSetupCard(_ attention: MenuSetupAttentionPresentation) -> some View {
        let color = tone(attention.tone)
        return HStack(spacing: 10) {
            StatusDot(color: color)
            (Text(attention.title).fontWeight(.bold).foregroundColor(.white)
                + Text(" · \(attention.detail)").foregroundColor(SnoozyColors.notchDetail))
                .font(.system(size: 13))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 8)
            Button(attention.actionTitle) { openSetup(attention) }
                .buttonStyle(NotchPillButtonStyle())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(0.12)))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(color.opacity(0.35))
        )
    }

    private func tone(_ tone: MenuSetupAttentionPresentation.Tone) -> Color {
        switch tone {
        case .setup: SnoozyColors.setupYellow
        case .attention: SnoozyColors.orange
        }
    }

    private func openSetup(_ attention: MenuSetupAttentionPresentation) {
        if attention.opensClosedLid {
            model.requestedSettingsPane = .closedLid
        }
        showSettings()
    }

    private var alertsTip: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "bell.badge")
                .font(.system(size: 15))
                .foregroundStyle(isNotch ? SnoozyColors.moon : SnoozyColors.navy)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text(AlertsTipPolicy.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(AlertsTipPolicy.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Button("Turn On") { model.setDesktopAlerts(true) }
                        .buttonStyle(DurationChipStyle(surface: surface, isSelected: true))
                    Button("Not Now") { model.dismissAlertsTip() }
                        .buttonStyle(DurationChipStyle(surface: surface))
                }
                .padding(.top, 2)
            }

            Spacer(minLength: 0)
        }
        .padding(10)
        .noticeCard(isNotch)
    }

    private var sessionBoard: some View {
        let items = boardItems
        let gapCount = items.indices.filter { rowGap(at: $0, in: items) > 0 }.count
        return ScrollView {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    Group {
                        switch item {
                        case .section:
                            Color.clear
                                .frame(height: RowMetrics.sectionHeaderHeight)
                                .accessibilityHidden(true)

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
                    .onHover { hovering in
                        if hovering, let folder = expandedFolderID(of: item) {
                            hoveredFolderRows[item.id] = folder
                        } else {
                            hoveredFolderRows[item.id] = nil
                        }
                    }
                    .padding(.top, rowGap(at: index, in: items))
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(.horizontal, isNotch ? 0 : 6)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: MenuActivityViewportMetrics.height(for: items) + 6 * CGFloat(gapCount))
        .onChange(of: items) { _, current in
            hoveredFolderRows = hoveredFolderRows.filter { id, folder in
                current.contains { $0.id == id && expandedFolderID(of: $0) == folder }
            }
        }
    }

    private func rowGap(at index: Int, in items: [MenuRepositoryLayoutItem]) -> CGFloat {
        isNotch && index > 0 && !items[index].isGroupedSession ? 6 : 0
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
        guard isNotch else { return items }
        return items.filter {
            if case .section = $0 { return false }
            return true
        }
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
        withAnimation(.snappy) {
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
            menuCommand("Settings…", shortcut: "⌘,") { showSettings() }
                .keyboardShortcut(",")
            menuCommand("Quit Snoozy", shortcut: "⌘Q") { model.cleanQuit() }
                .keyboardShortcut("q")
        }
    }

    private var notchFooter: some View {
        let status = closedLidStatus
        return HStack(spacing: 12) {
            HStack(spacing: 6) {
                StatusDot(color: closedLidColor(status.tone))
                Text(status.text)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 8)
            HStack(spacing: 16) {
                Button("Settings") { showSettings() }
                    .keyboardShortcut(",")
                Button("Quit") { model.cleanQuit() }
                    .keyboardShortcut("q")
            }
            .buttonStyle(.plain)
        }
        .font(.system(size: 12.5))
        .foregroundStyle(SnoozyColors.notchMuted)
    }

    private var closedLidStatus: NotchClosedLidStatus {
        NotchClosedLidStatus.resolve(
            closedLidEnabled: model.keepWorkingWithLidClosed,
            recoveryState: model.daemonRecoveryState,
            reconnectPending: model.daemonReconnectGrace.isPending
        )
    }

    private func closedLidColor(_ tone: NotchClosedLidStatus.Tone) -> Color {
        switch tone {
        case .ready: SnoozyColors.workingGreen
        case .setup: SnoozyColors.setupYellow
        case .attention: SnoozyColors.orange
        case .off: SnoozyColors.quietGrey
        }
    }

    private func menuCommand(
        _ title: String,
        shortcut: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .foregroundStyle(SnoozyColors.ink)
                Spacer(minLength: 12)
                Text(shortcut)
                    .foregroundStyle(SnoozyColors.secondaryText)
            }
            .font(.system(size: 13.5))
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 26)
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
            closedLidAwaitsApproval: {
                if case .approvalRequired = model.daemonRecoveryState { return true }
                return false
            }(),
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
    let isNotch: Bool

    func body(content: Content) -> some View {
        if isNotch {
            content
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(SnoozyColors.notchRow))
        } else {
            content
                .overlay(alignment: .top) {
                    Rectangle().fill(SnoozyColors.menuLine).frame(height: 1)
                }
                .overlay(alignment: .bottom) {
                    Rectangle().fill(SnoozyColors.menuLine).frame(height: 1)
                }
        }
    }
}

private extension View {
    @ViewBuilder
    func noticeCard(_ isNotch: Bool) -> some View {
        if isNotch {
            background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(SnoozyColors.notchRow))
        } else {
            menuCard()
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
                            AgentLogo(toolID: toolID)
                                .frame(width: 14, height: 14)
                        }
                    }
                }

                Text(group.sessionCountText)
                    .font(.system(size: 12))
                    .foregroundStyle(surface == .notch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 12)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, surface == .notch ? 10 : 8)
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
        .padding(.horizontal, isNotch ? 10 : 8)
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
        if session.isWaiting {
            let shape = RoundedRectangle(cornerRadius: isNotch ? 12 : 10, style: .continuous)
            shape
                .fill(isNotch ? SnoozyColors.orange.opacity(hoverLift ? 0.2 : 0.14) : SnoozyColors.needsYouFill)
                .overlay(shape.strokeBorder(
                    isNotch ? SnoozyColors.orange.opacity(0.4) : SnoozyColors.needsYouStroke
                ))
        } else if isNotch, !isGrouped {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(hoverLift ? 0.11 : 0.07))
        } else if hoverLift {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.08))
        }
    }

    private var summary: some View {
        HStack(spacing: 10) {
            SessionLogoTile(
                toolID: session.toolID,
                side: isGrouped ? 26 : (isNotch ? 28 : 32),
                surface: surface
            )
            VStack(alignment: .leading, spacing: 1) {
                Text(isGrouped ? session.toolName : session.project)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    StatusDot(color: dotColor)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(subtitleColor)
                        .lineLimit(1)
                        .contentTransition(.opacity)
                }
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
        return session.isWorking ? SnoozyColors.workingGreen : SnoozyColors.quietGrey
    }

    private var subtitleColor: Color {
        if session.isWaiting { return SnoozyColors.needsYouText }
        return isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText
    }

    private var activeTime: some View {
        Text(session.activeTimeText)
            .font(.system(size: 12).monospacedDigit())
            .foregroundStyle(isNotch ? SnoozyColors.notchFaint : SnoozyColors.rowTime)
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
                SessionLogoTile(toolID: "", side: isNotch ? 28 : 32, surface: surface)
                VStack(alignment: .leading, spacing: 1) {
                    Text(hold.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    HStack(spacing: 6) {
                        StatusDot(color: SnoozyColors.workingGreen)
                        Text(hold.subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(hold.elapsedText)
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(isNotch ? SnoozyColors.notchFaint : SnoozyColors.rowTime)
                .lineLimit(1)
                .help("Holding for \(hold.elapsedText)")
        }
        .padding(.horizontal, isNotch ? 10 : 8)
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
