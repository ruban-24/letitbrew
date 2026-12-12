import CoreGraphics

public enum SessionQuietCue: String, Equatable, Sendable {
    case idle = "Idle"
    case noUpdate = "No update"

    public init?(_ state: MenuSessionState) {
        switch state {
        case .idle: self = .idle
        case .leaseEnded: self = .noUpdate
        case .working, .monitoring, .waitingForAnswer, .waitingForApproval: return nil
        }
    }

    static func shared(by sessions: [MenuSessionPresentation]) -> SessionQuietCue? {
        guard let first = sessions.first, sessions.allSatisfy({ $0.state == first.state }) else { return nil }
        return SessionQuietCue(first.state)
    }
}

public enum SessionButtonMetrics {
    public static let height: CGFloat = 30
    public static let spacing: CGFloat = 6
    public static let cueGap: CGFloat = 6
    static let chromeWidth: CGFloat = 41
    static let eyeWidth: CGFloat = 12
    static let sharedCueChrome: CGFloat = 25
    static let maximumPerLine = 3
    static let minimumFolderWidth: CGFloat = 90
    static let folderIconWidth: CGFloat = 25

    static func folderWidth(nameWidth: CGFloat, on surface: MenuSurface) -> CGFloat {
        min(surface == .notch ? 166 : 140, max(minimumFolderWidth, folderIconWidth + nameWidth.rounded(.up)))
    }

    static func textCapacity(for textWidth: CGFloat) -> CGFloat {
        [27, 43, 55].first { textWidth <= $0 } ?? textWidth.rounded(.up)
    }

    static func width(textCapacity: CGFloat, hasEye: Bool, cueWidth: CGFloat?) -> CGFloat {
        textCapacity + chromeWidth + (hasEye ? eyeWidth : 0) + (cueWidth.map { $0.rounded(.up) + cueGap } ?? 0)
    }

    static func lines(widths: [CGFloat], available: CGFloat) -> [Range<Int>] {
        var lines: [Range<Int>] = []
        var start = 0
        var used: CGFloat = 0
        for (index, width) in widths.enumerated() {
            let isFull = index - start == maximumPerLine || used + spacing + width > available
            if index > start, isFull {
                lines.append(start..<index)
                start = index
            }
            used = index == start ? width : used + spacing + width
        }
        return widths.isEmpty ? [] : lines + [start..<widths.count]
    }
}

public struct SessionButtonSlot: Identifiable, Equatable, Sendable {
    public let id: String
    public let shortID: String
    public let width: CGFloat
    public let hasEye: Bool
    public let cue: SessionQuietCue?
    let textCapacity: CGFloat

    public func time(
        for session: MenuSessionPresentation,
        measure: (String) -> CGFloat
    ) -> SessionTimeText? {
        guard let time = session.isWaiting ? session.waitingTime : session.activeTime else { return nil }
        if let clock = time.clock, measure(time.text) > textCapacity { return .clock(clock) }
        return .regular(time.text)
    }
}

public enum SessionTimeText: Equatable, Sendable {
    case regular(String)
    case clock(String)
}

public struct SessionFolderPlan: Identifiable, Equatable, Sendable {
    public let id: String
    public let project: String
    public let slots: [SessionButtonSlot]
    public let lines: [Range<Int>]
    public let sharedCue: SessionQuietCue?

    public var height: CGFloat {
        let count = CGFloat(lines.count)
        let buttons = SessionButtonMetrics.height * count + SessionButtonMetrics.spacing * (count - 1)
        return max(MenuBoardMetrics.rowHeight, 16 + buttons)
    }

    public func sessions(in contents: MenuBoardContents) -> [MenuSessionPresentation] {
        slots.compactMap { contents.session($0.id) }
    }

    public func sharedCue(in contents: MenuBoardContents) -> SessionQuietCue? {
        sharedCue.flatMap { SessionQuietCue.shared(by: sessions(in: contents)) == $0 ? $0 : nil }
    }

    init(
        _ folder: MenuRepositoryPresentation,
        surface: MenuSurface,
        measure: (String) -> CGFloat,
        measureName: (String) -> CGFloat
    ) {
        let cue = SessionQuietCue.shared(by: folder.sessions.map(\.session))
        id = folder.id
        project = folder.project
        sharedCue = cue
        slots = folder.sessions.map { item in
            let capacity = SessionButtonMetrics.textCapacity(for: measure(item.session.activeTimeText))
            let ownCue = cue == nil ? SessionQuietCue(item.session.state) : nil
            return SessionButtonSlot(
                id: item.id,
                shortID: item.shortID,
                width: SessionButtonMetrics.width(
                    textCapacity: capacity,
                    hasEye: item.session.isMonitoring,
                    cueWidth: ownCue.map { measure($0.rawValue) }
                ),
                hasEye: item.session.isMonitoring,
                cue: ownCue,
                textCapacity: capacity
            )
        }
        let cueRoom = cue.map { measure($0.rawValue).rounded(.up) + SessionButtonMetrics.sharedCueChrome } ?? 0
        lines = SessionButtonMetrics.lines(
            widths: slots.map(\.width),
            available: MenuBoardMetrics.contentWidth(on: surface)
                - SessionButtonMetrics.folderWidth(nameWidth: measureName(folder.project), on: surface)
                - SessionButtonMetrics.spacing - cueRoom
        )
    }
}

public enum MenuBoardMetrics {
    public static let sectionHeaderHeight: CGFloat = 24
    public static let rowHeight: CGFloat = 50
    public static let notchTopPadding: CGFloat = 10
    public static let notchBottomPadding: CGFloat = 16
    static let maximumHeight: CGFloat = 320

    static func contentWidth(on surface: MenuSurface) -> CGFloat {
        surface == .notch ? 472 : 344
    }
}

public struct MenuBoardPlan: Equatable, Sendable {
    public enum Divider: Equatable, Sendable {
        case row
        case quiet
    }

    public enum Content: Equatable, Sendable {
        case section(MenuBoardSection)
        case waiting(MenuRepositorySessionPresentation)
        case folder(SessionFolderPlan)
        case hold(Int32)
    }

    public struct Row: Identifiable, Equatable, Sendable {
        public let id: MenuRepositoryLayoutItem.ID
        public let content: Content
        public let gap: CGFloat
        public let divider: Divider?
        public let height: CGFloat
        let startsQuietRows: Bool
    }

    public let rows: [Row]

    public init(
        items: [MenuRepositoryLayoutItem],
        surface: MenuSurface,
        measure: (String) -> CGFloat,
        measureName: (String) -> CGFloat
    ) {
        rows = items.indices.map { index in
            let item = items[index]
            let content: Content
            let height: CGFloat
            switch item {
            case .section(let section):
                content = .section(section)
                height = MenuBoardMetrics.sectionHeaderHeight
            case .waiting(let session):
                content = .waiting(session)
                height = MenuBoardMetrics.rowHeight
            case .folder(let folder):
                let plan = SessionFolderPlan(folder, surface: surface, measure: measure, measureName: measureName)
                content = .folder(plan)
                height = plan.height
            case .hold(let hold):
                content = .hold(hold.id)
                height = MenuBoardMetrics.rowHeight
            }
            let previous = index > 0 ? items[index - 1] : nil
            return Row(
                id: item.id,
                content: content,
                gap: Self.gap(after: previous, before: item, on: surface),
                divider: surface == .menu ? Self.divider(after: previous, before: item) : nil,
                height: height,
                startsQuietRows: previous.map { Self.startsQuiet(item, after: $0) } ?? false
            )
        }
    }

    public var hasWaiting: Bool {
        rows.contains { if case .waiting = $0.content { true } else { false } }
    }

    public var height: CGFloat {
        min(rows.reduce(0) { $0 + $1.gap + $1.height }, MenuBoardMetrics.maximumHeight)
    }

    public var sessionIDs: [String] {
        rows.flatMap { row -> [String] in
            switch row.content {
            case .waiting(let session): [session.id]
            case .folder(let folder): folder.slots.map(\.id)
            case .section, .hold: []
            }
        }
    }

    public var repeatedFolderNames: Set<String> {
        Set(Dictionary(grouping: folders, by: \.project).filter { $0.value.count > 1 }.keys)
    }

    public func slot(_ id: String) -> SessionButtonSlot? {
        folders.lazy.flatMap(\.slots).first { $0.id == id }
    }

    public func hasLine(below id: String) -> Bool {
        folders.contains { folder in
            folder.lines.dropLast().contains { folder.slots[$0].contains { $0.id == id } }
        }
    }

    private var folders: [SessionFolderPlan] {
        rows.compactMap { if case .folder(let folder) = $0.content { folder } else { nil } }
    }

    public func isVacant(_ row: Row, in contents: MenuBoardContents) -> Bool {
        switch row.content {
        case .section(let section):
            return rows(under: section).allSatisfy { isVacant($0, in: contents) }
        case .waiting(let session):
            return contents.session(session.id) == nil
        case .folder(let folder):
            return folder.sessions(in: contents).isEmpty
        case .hold(let id):
            return contents.hold(id) == nil
        }
    }

    public func focusTarget(afterRemoving id: String, in contents: MenuBoardContents) -> MenuFocus? {
        guard contents.session(id) == nil, let index = sessionIDs.firstIndex(of: id) else { return nil }
        let candidates = sessionIDs[(index + 1)...] + sessionIDs[..<index].reversed()
        guard let next = candidates.lazy.compactMap(contents.session).first else { return .settings }
        return next.agentPID == nil && slot(next.id) == nil ? .stopTracking(next.id) : .open(next.id)
    }

    private func rows(under section: MenuBoardSection) -> ArraySlice<Row> {
        guard let start = rows.firstIndex(where: { $0.content == .section(section) }) else { return [] }
        return rows[(start + 1)...].prefix {
            if case .section = $0.content { return false }
            return !$0.startsQuietRows
        }
    }

    private static func gap(
        after previous: MenuRepositoryLayoutItem?,
        before item: MenuRepositoryLayoutItem,
        on surface: MenuSurface
    ) -> CGFloat {
        guard let previous else { return 0 }
        if case .section = previous { return 0 }
        if surface == .notch { return 6 }
        if case .section = item { return 6 }
        if case .waiting = previous, case .waiting = item { return 4 }
        return startsQuiet(item, after: previous) ? 8 : 0
    }

    private static func divider(
        after previous: MenuRepositoryLayoutItem?,
        before item: MenuRepositoryLayoutItem
    ) -> Divider? {
        guard let previous else { return nil }
        if startsQuiet(item, after: previous) { return .quiet }
        switch (previous, item) {
        case (.folder, .folder), (.folder, .hold), (.hold, .hold): return .row
        default: return nil
        }
    }

    private static func startsQuiet(
        _ item: MenuRepositoryLayoutItem,
        after previous: MenuRepositoryLayoutItem
    ) -> Bool {
        guard case .folder(let folder) = item, folder.isQuiet else { return false }
        if case .folder(let previous) = previous { return !previous.isQuiet }
        return true
    }
}

public struct MenuBoardContents: Equatable, Sendable {
    public let sessions: [MenuSessionPresentation]
    public let idle: [MenuSessionPresentation]
    public let holds: [MenuHoldPresentation]

    public init(
        sessions: [MenuSessionPresentation],
        idle: [MenuSessionPresentation],
        holds: [MenuHoldPresentation]
    ) {
        self.sessions = sessions
        self.idle = idle
        self.holds = holds
        sessionsByID = Dictionary((sessions + idle).map { ($0.id, $0) }) { first, _ in first }
    }

    private let sessionsByID: [String: MenuSessionPresentation]

    public func session(_ id: String) -> MenuSessionPresentation? { sessionsByID[id] }

    public func hold(_ id: Int32) -> MenuHoldPresentation? { holds.first { $0.id == id } }
}
