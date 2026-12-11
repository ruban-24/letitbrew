import AppKit
import LetItBrewAppCore
import LetItBrewCore
import SwiftUI

struct MenuBarStatusIcon: View {
    let look: SnoozyLook
    let mood: SnoozyMood
    let toolTip: String
    var style = SnoozyImages.Style.menuBar
    private static let size: CGFloat = 18

    @State private var frame = 0
    @State private var reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    @State private var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var frameCount: Int {
        look.frameCount(for: mood, reduceMotion: reduceMotion, lowPowerMode: lowPowerMode)
    }

    var body: some View {
        Image(nsImage: SnoozyImages.image(
            look: look,
            mood: mood,
            frame: frameCount > 1 ? frame % frameCount : 0,
            side: Self.size,
            style: style
        ))
        .task(id: frameCount) {
            frame = 0
            guard frameCount > 1 else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: SnoozyLook.frameInterval)
                frame = SnoozyLook.frame(after: frame, count: frameCount)
            }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(
            for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification
        )) { _ in
            reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        }
        .onReceive(NotificationCenter.default.publisher(
            for: Notification.Name.NSProcessInfoPowerStateDidChange
        ).receive(on: RunLoop.main)) { _ in
            lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .onAppear { MenuBarStatusItemToolTip.apply(toolTip) }
        .onChange(of: toolTip) { _, newValue in MenuBarStatusItemToolTip.apply(newValue) }
    }
}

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

@MainActor
enum SnoozyImages {
    enum Style: Hashable {
        case menuBar
        case onBlack
        case colour
    }

    private struct Key: Hashable {
        let look: SnoozyLook
        let mood: SnoozyMood
        let frame: Int
        let side: CGFloat
        let style: Style
    }

    private static var cache: [Key: NSImage] = [:]

    static func image(
        look: SnoozyLook,
        mood: SnoozyMood,
        frame: Int,
        side: CGFloat,
        style: Style
    ) -> NSImage {
        let key = Key(look: look, mood: mood, frame: frame, side: side, style: style)
        if let image = cache[key] { return image }

        let isTemplate = style == .menuBar && mood != .needsYou
        let image = NSImage(size: NSSize(width: side, height: side), flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let dot = NSColor.systemOrange.cgColor
            let drawing: SnoozyStyle = switch style {
            case .colour: .colour(dot: dot)
            case .onBlack: .template(ink: NSColor.white.cgColor, dot: dot)
            case .menuBar: .template(
                ink: isTemplate ? NSColor.black.cgColor : NSColor.labelColor.cgColor,
                dot: dot
            )
            }
            look.draw(
                in: context,
                mood: mood,
                frame: frame,
                scale: min(rect.width, rect.height) / SnoozyLook.canvas,
                style: drawing
            )
            return true
        }
        image.isTemplate = isTemplate
        if !isTemplate { image.cacheMode = .never }
        cache[key] = image
        return image
    }
}

@MainActor
private enum MenuBarStatusItemToolTip {
    static func apply(_ text: String) {
        DispatchQueue.main.async {
            for window in NSApp.windows where window.className == "NSStatusBarWindow" {
                guard let button = statusBarButton(in: window.contentView) else { continue }
                button.toolTip = text
            }
        }
    }

    private static func statusBarButton(in view: NSView?) -> NSStatusBarButton? {
        guard let view else { return nil }
        if let button = view as? NSStatusBarButton { return button }
        for subview in view.subviews {
            if let button = statusBarButton(in: subview) { return button }
        }
        return nil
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
    @EnvironmentObject private var model: LetItBrewAppModel
    @Environment(\.openSettings) private var openSettings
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
    }

    private var ordinaryContent: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 12)

            KeepAwakeRowView()
                .padding(.horizontal, 16)
                .padding(.top, 2)
                .padding(.bottom, 10)

            if !boardItems.isEmpty {
                sessionBoard
                    .padding(.bottom, 4)
            }

            if !otherSupplementaryRows.isEmpty || setupAttention != nil || model.showsAlertsTip {
                VStack(spacing: 6) {
                    ForEach(Array(otherSupplementaryRows.enumerated()), id: \.offset) { _, row in
                        supplementaryRow(row)
                    }
                    if let setupAttention {
                        setupAttentionRow(setupAttention)
                    }
                    if model.showsAlertsTip {
                        alertsTip
                    }
                }
                .padding(.horizontal, 6)
                .padding(.top, 4)
                .padding(.bottom, 8)
            }

            menuDivider
            footer
                .padding(6)
        }
        .frame(width: 344)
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

    private var menuDivider: some View {
        Divider()
            .padding(.horizontal, 12)
    }

    private var uninstallRecovery: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Uninstall needs attention", systemImage: "exclamationmark.circle.fill")
                .font(.headline)
                .foregroundStyle(.orange)
            Text("Cleanup still needs your attention. Open the instructions to finish and quit Snoozy.")
                .font(.callout)
                .foregroundStyle(.secondary)
            Button("Show Cleanup Instructions") { showSettings() }
                .buttonStyle(.borderedProminent)
        }
        .padding(16)
        .frame(width: 344, alignment: .leading)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 12) {
                Text(model.reason)
                    .font(.body.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .accessibilityAddTraits(.isHeader)

                Spacer(minLength: 8)

                Toggle("Snoozy enabled", isOn: Binding(
                    get: { model.isEnabled },
                    set: { model.setEnabled($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
                .accessibilityHint("Controls whether working agents may keep this Mac awake")
            }
            Text(headerDetail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if let batteryPresentation {
                batteryLine(batteryPresentation)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func batteryLine(_ presentation: MenuBatteryPresentation) -> some View {
        Label {
            Text(presentation.text)
        } icon: {
            Image(systemName: presentation.isAttention
                  ? "exclamationmark.triangle.fill"
                  : MenuBatteryIconPolicy.systemImageName(
                    percent: model.currentPower.batteryPercent
                  ))
                .accessibilityHidden(true)
        }
        .font(.subheadline)
        .foregroundStyle(presentation.isAttention ? Color.orange : Color.secondary)
        .padding(.top, 2)
    }

    @ViewBuilder
    private func supplementaryRow(_ row: MenuSupplementaryRow) -> some View {
        switch row {
        case .holdReleaseFailure(let message):
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)

                Text(message)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)

                Button("Retry") { model.setEnabled(false) }
                    .controlSize(.small)
                    .help("Try to release every sleep hold again")
            }
            .padding(10)
            .menuCard()

        case .battery(let presentation):
            batteryLine(presentation)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)

        case .update(let version):
            Button {
                model.presentAvailableUpdate(on: .menuBar)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.down.circle.fill")
                        .foregroundStyle(Color(.brewPurple))
                        .accessibilityHidden(true)
                    Text("Update \(version.description) available")
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 10)
                .frame(height: 30)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .popoverHoverHighlight()
        }
    }

    private func setupAttentionRow(_ attention: MenuSetupAttentionPresentation) -> some View {
        Button {
            if attention.opensClosedLid {
                model.requestedSettingsPane = .closedLid
            }
            showSettings()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: attention.systemImageName)
                    .font(.system(size: 16))
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 1) {
                    Text(attention.title)
                        .fontWeight(.medium)
                    Text(attention.detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .menuCard()
    }

    private var alertsTip: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "bell.badge")
                .font(.system(size: 15))
                .foregroundStyle(Color(.brewPurple))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text(AlertsTipPolicy.title)
                    .fontWeight(.medium)
                    .fixedSize(horizontal: false, vertical: true)
                Text(AlertsTipPolicy.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button("Turn On") { model.setDesktopAlerts(true) }
                        .buttonStyle(.borderedProminent)
                    Button("Not Now") { model.dismissAlertsTip() }
                }
                .controlSize(.small)
                .padding(.top, 2)
            }

            Spacer(minLength: 0)
        }
        .padding(10)
        .menuCard()
    }

    private var sessionBoard: some View {
        let items = boardItems
        return ScrollView {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    Group {
                        switch item {
                        case .section(let section):
                            Text(section.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 10)
                                .padding(.top, 6)
                                .frame(
                                    maxWidth: .infinity,
                                    minHeight: RowMetrics.sectionHeaderHeight,
                                    maxHeight: RowMetrics.sectionHeaderHeight,
                                    alignment: .leading
                                )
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
                                    { model.bringSessionForward(agentPID: pid) }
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
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(.horizontal, 6)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: MenuActivityViewportMetrics.height(for: items))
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
        MenuBoardLayoutPolicy.items(
            waiting: model.sessions.filter(\.isWaiting),
            groups: model.sessionGroups,
            holds: model.holdRows,
            expandedRepositoryID: expandedRepositoryID
        )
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

    private func menuCommand(
        _ title: String,
        shortcut: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer(minLength: 12)
                Text(shortcut)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 26)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popoverHoverHighlight()
    }

    private var headerDetail: String {
        if let manualSessionHeaderDetail = model.manualSessionHeaderDetail {
            return manualSessionHeaderDetail
        }
        let context: MenuHeaderDetailContext = switch model.presentationState {
        case .awake: .awake
        case .idle: .idle
        case .paused: .paused
        }
        return MenuHeaderDetailCopy.resolve(
            context: context,
            rows: model.sessions,
            holdCount: model.holdRows.count
        )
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
    }
}

private struct RepositoryGroupRowView: View {
    let group: MenuRepositoryPresentation
    let isExpanded: Bool
    let highlightsOnHover: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 10) {
                Image(systemName: "folder")
                    .foregroundStyle(.secondary)
                    .frame(width: 20)
                    .accessibilityHidden(true)

                Text(group.project)
                    .fontWeight(.medium)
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
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 12)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 10)
            .frame(height: RowMetrics.repositoryHeaderHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popoverHoverHighlight(highlightsOnHover)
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
    @State private var isHovered = false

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
                        .foregroundStyle(.secondary)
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
        .padding(.horizontal, 10)
        .frame(height: isGrouped ? RowMetrics.groupedSessionHeight : RowMetrics.sessionHeight)
        .background(
            isHovered && onOpen != nil ? Color.primary.opacity(0.08) : .clear,
            in: RoundedRectangle(cornerRadius: 6)
        )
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

    private var summary: some View {
        HStack(spacing: 10) {
            AgentLogo(toolID: session.toolID)
                .frame(width: 20, height: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(isGrouped ? session.toolName : session.project)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    stateDot
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(stateTextStyle)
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

    private var stateDot: some View {
        Circle()
            .fill(session.isWaiting
                  ? Color.orange
                  : session.isWorking ? Color.green.opacity(0.75) : Color.secondary)
            .frame(width: 6, height: 6)
    }

    private var activeTime: some View {
        Text(session.activeTimeText)
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(.tertiary)
            .lineLimit(1)
            .help("Active for \(session.activeTimeText)")
    }

    private var stateTextStyle: AnyShapeStyle {
        session.isWaiting ? AnyShapeStyle(Color.orange) : AnyShapeStyle(.secondary)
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

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 10) {
                AgentLogo(toolID: "")
                    .frame(width: 20, height: 20)
                VStack(alignment: .leading, spacing: 1) {
                    Text(hold.title)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color.green.opacity(0.75))
                            .frame(width: 6, height: 6)
                        Text(hold.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(hold.elapsedText)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .help("Holding for \(hold.elapsedText)")
        }
        .padding(.horizontal, 10)
        .frame(height: RowMetrics.sessionHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(hold.title), \(hold.subtitle), active for \(hold.elapsedText)")
    }
}

struct AgentLogo: View {
    let toolID: String

    var body: some View {
        Group {
            switch toolID.lowercased() {
            case "claude":
                Image("ClaudeAgent")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "codex":
                Image("CodexAgent")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "opencode":
                Image("OpenCodeAgent")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "pi":
                Image("PiAgent")
                    .renderingMode(.template)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "copilot":
                Image("CopilotAgent")
                    .renderingMode(.template)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "cursor":
                Image("CursorAgent")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "gemini":
                Image("GeminiAgent")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "qwen":
                Image("QwenAgent")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "kimi":
                Image("KimiAgent")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            default:
                Image(systemName: "terminal")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.secondary)
                    .padding(3)
            }
        }
        .accessibilityHidden(true)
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
