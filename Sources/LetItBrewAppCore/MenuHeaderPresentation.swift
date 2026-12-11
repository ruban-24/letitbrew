import Foundation

public enum MenuHeaderState: Equatable, Sendable {
    case awake
    case idle
    case paused
}

public struct MenuHeaderInput: Equatable, Sendable {
    public let state: MenuHeaderState
    public let awakeSince: Date?
    public let lastStretch: DateInterval?
    public let rows: [MenuSessionPresentation]
    public let holdCount: Int
    public let releaseConstraint: MenuHeaderCopy.ReleaseConstraint?
    public let manualSessionDetail: String?

    public init(
        state: MenuHeaderState,
        awakeSince: Date?,
        lastStretch: DateInterval?,
        rows: [MenuSessionPresentation],
        holdCount: Int,
        releaseConstraint: MenuHeaderCopy.ReleaseConstraint?,
        manualSessionDetail: String?
    ) {
        self.state = state
        self.awakeSince = awakeSince
        self.lastStretch = lastStretch
        self.rows = rows
        self.holdCount = holdCount
        self.releaseConstraint = releaseConstraint
        self.manualSessionDetail = manualSessionDetail
    }
}

public struct MenuHeaderPresentation: Equatable, Sendable {
    public enum Headline: Equatable, Sendable {
        case awakeFor(since: Date)
        case text(String)
    }

    public let eyebrow: String
    public let headline: Headline
    public let detail: String?
    public let notchDetail: String?
    public let needsYou: Bool
    public let agentToolIDs: [String]
}

public enum MenuHeaderPresentationPolicy {
    public static func resolve(
        _ input: MenuHeaderInput,
        formatTime: (Date) -> String
    ) -> MenuHeaderPresentation {
        switch input.state {
        case .awake:
            return MenuHeaderPresentation(
                eyebrow: input.awakeSince == nil ? "AWAKE" : "AWAKE FOR",
                headline: input.awakeSince.map { .awakeFor(since: $0) } ?? .text("Keeping your Mac awake"),
                detail: input.manualSessionDetail
                    ?? agentSummary(rows: input.rows, holdCount: input.holdCount),
                notchDetail: compactSummary(rows: input.rows, holdCount: input.holdCount),
                needsYou: input.rows.contains(where: \.isWaiting),
                agentToolIDs: toolIDs(input.rows)
            )
        case .paused:
            return text(eyebrow: "PAUSED", title: "Snoozy is paused", detail: "Your Mac sleeps as usual")
        case .idle:
            if let constraint = input.releaseConstraint {
                return text(
                    eyebrow: "SLEEP HOLD RELEASED",
                    title: constraint.message,
                    detail: input.manualSessionDetail
                        ?? agentSummary(rows: input.rows, holdCount: input.holdCount),
                    agentToolIDs: toolIDs(input.rows)
                )
            }
            if input.rows.contains(where: \.isWaiting) {
                return text(
                    eyebrow: "NO AGENTS WORKING",
                    title: "Your Mac can sleep",
                    detail: agentSummary(rows: input.rows, holdCount: input.holdCount),
                    needsYou: true
                )
            }
            let detail = input.lastStretch.map {
                "Last kept awake \(AwakeStretch.format($0.duration)) · ended \(formatTime($0.end))"
            }
            return text(eyebrow: "NO AGENTS WORKING", title: "Your Mac can sleep", detail: detail)
        }
    }

    private static func text(
        eyebrow: String,
        title: String,
        detail: String?,
        needsYou: Bool = false,
        agentToolIDs: [String] = []
    ) -> MenuHeaderPresentation {
        MenuHeaderPresentation(
            eyebrow: eyebrow,
            headline: .text(title),
            detail: detail,
            notchDetail: detail,
            needsYou: needsYou,
            agentToolIDs: agentToolIDs
        )
    }

    private static func agentSummary(rows: [MenuSessionPresentation], holdCount: Int) -> String {
        let waiting = rows.count(where: \.isWaiting)
        let monitoring = rows.count(where: \.isMonitoring)
        let working = rows.count(where: \.isWorking) - monitoring
        var parts: [String] = []
        if waiting > 0 {
            parts.append(waiting == 1 ? "1 agent needs you" : "\(waiting) agents need you")
        }
        if working > 0 {
            parts.append(parts.isEmpty ? agents(working) + " working" : "\(working) working")
        }
        if monitoring > 0 {
            parts.append(parts.isEmpty ? agents(monitoring) + " monitoring" : "\(monitoring) monitoring")
        }
        if holdCount > 0 { parts.append(commands(holdCount)) }
        return parts.isEmpty ? "No agents working" : parts.joined(separator: " · ")
    }

    private static func compactSummary(rows: [MenuSessionPresentation], holdCount: Int) -> String {
        let waiting = rows.count(where: \.isWaiting)
        let active = waiting + rows.count(where: \.isWorking)
        var parts: [String] = []
        if active > 0 { parts.append(agents(active)) }
        if waiting > 0 { parts.append("\(waiting) needs you") }
        if holdCount > 0 { parts.append(commands(holdCount)) }
        return parts.isEmpty ? "No agents working" : parts.joined(separator: " · ")
    }

    private static func commands(_ count: Int) -> String {
        count == 1 ? "1 command holding" : "\(count) commands holding"
    }

    private static func agents(_ count: Int) -> String {
        count == 1 ? "1 agent" : "\(count) agents"
    }

    private static func toolIDs(_ rows: [MenuSessionPresentation]) -> [String] {
        var seen: Set<String> = []
        return rows.map(\.toolID).filter { seen.insert($0).inserted }
    }
}

public enum MenuSurface: Equatable, Sendable {
    case menu
    case notch
}

public enum MenuSection: Equatable, Sendable {
    case header
    case keepAwake
    case notices
    case board
    case footer
}

public enum MenuSectionOrderPolicy {
    public static func sections(surface: MenuSurface, hasWaiting: Bool) -> [MenuSection] {
        switch surface {
        case .notch:
            [.header, .notices, .board, .keepAwake, .footer]
        case .menu where hasWaiting:
            [.header, .board, .keepAwake, .notices, .footer]
        case .menu:
            [.header, .keepAwake, .notices, .board, .footer]
        }
    }
}
