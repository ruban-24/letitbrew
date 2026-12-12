import Foundation
import LetItBrewCore

public struct AlertSettings: Equatable, Sendable {
    public var desktopAlerts: Bool
    public var needsYou: Bool
    public var finished: Bool
    public var stoppedForPower: Bool
    public var wifiDropped: Bool
    public var hideProjectNames: Bool
    public var phoneAlerts: Bool
    public var alwaysSendToPhone: Bool

    public init(
        desktopAlerts: Bool = false,
        needsYou: Bool = true,
        finished: Bool = true,
        stoppedForPower: Bool = true,
        wifiDropped: Bool = false,
        hideProjectNames: Bool = false,
        phoneAlerts: Bool = false,
        alwaysSendToPhone: Bool = false
    ) {
        self.desktopAlerts = desktopAlerts
        self.needsYou = needsYou
        self.finished = finished
        self.stoppedForPower = stoppedForPower
        self.wifiDropped = wifiDropped
        self.hideProjectNames = hideProjectNames
        self.phoneAlerts = phoneAlerts
        self.alwaysSendToPhone = alwaysSendToPhone
    }
}

public struct AlertPresence: Equatable, Sendable {
    public let lidClosed: Bool
    public let screenLocked: Bool
    public let secondsSinceLastInput: TimeInterval
    public let externalDisplay: Bool

    public init(
        lidClosed: Bool,
        screenLocked: Bool,
        secondsSinceLastInput: TimeInterval,
        externalDisplay: Bool = false
    ) {
        self.lidClosed = lidClosed
        self.screenLocked = screenLocked
        self.secondsSinceLastInput = secondsSinceLastInput
        self.externalDisplay = externalDisplay
    }

    public static let awayAfterNoInput: TimeInterval = 5 * 60

    public var isAway: Bool {
        (lidClosed && !externalDisplay) || screenLocked
            || secondsSinceLastInput >= Self.awayAfterNoInput
    }
}

public enum AlertWaitKind: Equatable, Sendable {
    case approval
    case answer
}

public struct AlertSessionObservation: Equatable, Sendable {
    public let id: String
    public let agent: String
    public let project: String
    public let wait: AlertWaitKind?
    public let working: Bool
    public let idle: Bool
    public let stateChangedAt: Date
    public let agentPID: Int32?

    public init(
        id: String,
        agent: String,
        project: String,
        wait: AlertWaitKind?,
        working: Bool = false,
        idle: Bool = false,
        stateChangedAt: Date,
        agentPID: Int32?
    ) {
        self.id = id
        self.agent = agent
        self.project = project
        self.wait = wait
        self.working = wait == nil && working
        self.idle = wait == nil && !self.working && idle
        self.stateChangedAt = stateChangedAt
        self.agentPID = agentPID
    }
}

public struct AlertSessionState: Equatable, Sendable {
    public let observation: AlertSessionObservation
    public let waitingSince: Date?
    public let workingSince: Date?
    var phoneOwed = false
}

public struct AlertHold: Equatable, Sendable {
    public let id: String
    public let label: String
    public let startedAt: Date
    public let endsAtTerminal: Bool

    public init(id: String, label: String, startedAt: Date, endsAtTerminal: Bool = false) {
        self.id = id
        self.label = label
        self.startedAt = startedAt
        self.endsAtTerminal = endsAtTerminal
    }

    public init(_ record: HoldRecord) {
        self.init(
            id: "\(record.pid).\(record.startedAt.timeIntervalSince1970)",
            label: record.label,
            startedAt: record.startedAt,
            endsAtTerminal: record.label == HoldRecord.terminalLabel
        )
    }
}

public struct AlertHoldResult: Equatable, Sendable {
    public let hold: AlertHold
    public let endedAt: Date
    public let exitStatus: Int32

    public init(hold: AlertHold, endedAt: Date, exitStatus: Int32) {
        self.hold = hold
        self.endedAt = endedAt
        self.exitStatus = exitStatus
    }
}

public struct AlertMachineState: Equatable, Sendable {
    public var held: Bool
    public var holdWanted: Bool
    public var releasedBy: PowerRule?
    public var lidClosed: Bool
    public var networkReachable: Bool?

    public init(
        held: Bool = false,
        holdWanted: Bool = false,
        releasedBy: PowerRule? = nil,
        lidClosed: Bool = false,
        networkReachable: Bool? = nil
    ) {
        self.held = held
        self.holdWanted = holdWanted
        self.releasedBy = releasedBy
        self.lidClosed = lidClosed
        self.networkReachable = networkReachable
    }
}

public struct AlertSnapshot: Equatable, Sendable {
    public let observedAt: Date
    public internal(set) var sessions: [AlertSessionState]
    public let holds: [AlertHold]
    public let endedHolds: [AlertHoldResult]
    public let reportedHolds: Set<String>
    public let machine: AlertMachineState
    public let networkDownSince: Date?

    public init(
        observedAt: Date,
        sessions: [AlertSessionObservation],
        holds: [AlertHold] = [],
        endedHolds: [AlertHoldResult] = [],
        machine: AlertMachineState = AlertMachineState(),
        previous: AlertSnapshot?
    ) {
        self.machine = machine
        self.observedAt = observedAt
        if machine.networkReachable == false, machine.lidClosed, machine.held {
            if let since = previous?.networkDownSince {
                networkDownSince = since
            } else if previous?.machine.networkReachable == true {
                networkDownSince = observedAt
            } else {
                networkDownSince = nil
            }
        } else {
            networkDownSince = nil
        }
        self.holds = holds
        self.endedHolds = endedHolds
        self.reportedHolds = Set(endedHolds.map(\.hold.id)).union(
            (previous?.reportedHolds ?? []).intersection(holds.map(\.id))
        )
        self.sessions = sessions.map { session in
            let before = previous?.sessions.first { $0.observation.id == session.id }
            let firstSeen = max(session.stateChangedAt, previous?.observedAt ?? .distantPast)
            if session.working {
                return AlertSessionState(
                    observation: session,
                    waitingSince: nil,
                    workingSince: before?.workingSince ?? firstSeen
                )
            }
            guard session.wait != nil else {
                return AlertSessionState(observation: session, waitingSince: nil, workingSince: nil)
            }
            if let before,
               let since = before.waitingSince,
               before.observation.stateChangedAt == session.stateChangedAt {
                return AlertSessionState(
                    observation: session,
                    waitingSince: since,
                    workingSince: nil,
                    phoneOwed: before.phoneOwed
                )
            }
            return AlertSessionState(observation: session, waitingSince: firstSeen, workingSince: nil)
        }
    }
}

public enum AlertKind: Equatable, Sendable {
    case needsYou
    case finished
    case stoppedForPower
    case wifiDropped
}

public enum AlertDestination: Hashable, Sendable {
    case desktop
    case phone
}

public struct Alert: Equatable, Sendable, Identifiable {
    public let id: String
    public let kind: AlertKind
    public let destinations: Set<AlertDestination>
    public let title: String
    public let body: String
    public let sessionID: String
    public let agentPID: Int32?
}

public struct AlertPreview: Equatable, Sendable {
    public let title: String
    public let body: String
}

public enum AlertPolicy {
    public static let needsYouDelay: TimeInterval = 30
    public static let finishedMinimum: TimeInterval = 3 * 60
    public static let wifiDroppedDelay: TimeInterval = 60

    public static func alerts(
        previous: AlertSnapshot?,
        current: inout AlertSnapshot,
        presence: AlertPresence,
        settings: AlertSettings
    ) -> [Alert] {
        guard let previous else { return [] }
        let destinations = destinations(presence: presence, settings: settings)
        var alerts: [Alert] = []
        if settings.needsYou {
            alerts += needsYouAlerts(previous: previous, current: &current, presence: presence,
                                     destinations: destinations, settings: settings)
        }
        guard !destinations.isEmpty else { return alerts }
        if settings.finished {
            alerts += finishedSessionAlerts(previous: previous, current: current,
                                            destinations: destinations, settings: settings)
            alerts += finishedHoldAlerts(previous: previous, current: current,
                                         destinations: destinations, settings: settings)
        }
        if settings.stoppedForPower,
           let alert = stoppedAlert(previous: previous, current: current, destinations: destinations) {
            alerts.append(alert)
        }
        if settings.wifiDropped,
           let alert = wifiAlert(previous: previous, current: current, destinations: destinations) {
            alerts.append(alert)
        }
        return alerts
    }

    public static func preview(settings: AlertSettings) -> AlertPreview {
        guard settings.desktopAlerts || settings.phoneAlerts else {
            return AlertPreview(title: "Alerts are off", body: "Turn on desktop or phone alerts.")
        }
        guard let alert = sample(settings: settings) else {
            return AlertPreview(title: "No alerts chosen", body: "Choose an alert below.")
        }
        return AlertPreview(title: alert.title, body: alert.body)
    }

    private static func sample(settings: AlertSettings) -> Alert? {
        let session = AlertSessionObservation(
            id: "preview",
            agent: AgentID.claude.rawValue,
            project: "snoozy",
            wait: .approval,
            stateChangedAt: Date(timeIntervalSince1970: 0),
            agentPID: nil
        )
        if settings.needsYou {
            return needsYou(session, wait: .approval, since: session.stateChangedAt,
                            destinations: [.desktop], settings: settings)
        }
        if settings.finished {
            return finished(session, since: session.stateChangedAt, worked: 12 * 60,
                            destinations: [.desktop], settings: settings)
        }
        if settings.stoppedForPower {
            return stopped(by: .batteryFloor(20), at: session.stateChangedAt, destinations: [.desktop])
        }
        if settings.wifiDropped {
            return wifiDropped(since: session.stateChangedAt, destinations: [.desktop])
        }
        return nil
    }

    private static func stoppedAlert(
        previous: AlertSnapshot,
        current: AlertSnapshot,
        destinations: Set<AlertDestination>
    ) -> Alert? {
        let machine = current.machine
        guard previous.machine.held, !machine.held, machine.holdWanted,
              let rule = machine.releasedBy
        else { return nil }
        return stopped(by: rule, at: current.observedAt, destinations: destinations)
    }

    private static func stopped(
        by rule: PowerRule,
        at observedAt: Date,
        destinations: Set<AlertDestination>
    ) -> Alert? {
        let body: String
        switch rule {
        case .unknownBattery: return nil
        case .connectedPowerOnly: body = "It switched to battery power."
        case .batteryFloor(let floor): body = "Battery reached \(floor)%."
        case .lowPowerMode: body = "Low Power Mode turned on."
        case .thermal: body = "It got too warm."
        }
        return Alert(
            id: "stopped.\(observedAt.timeIntervalSince1970)",
            kind: .stoppedForPower,
            destinations: destinations,
            title: "Your Mac stopped keeping awake",
            body: body,
            sessionID: "",
            agentPID: nil
        )
    }

    private static func wifiAlert(
        previous: AlertSnapshot,
        current: AlertSnapshot,
        destinations: Set<AlertDestination>
    ) -> Alert? {
        guard let since = current.networkDownSince,
              current.observedAt.timeIntervalSince(since) >= wifiDroppedDelay
        else { return nil }
        if previous.networkDownSince == since,
           previous.observedAt.timeIntervalSince(since) >= wifiDroppedDelay {
            return nil
        }
        return wifiDropped(since: since, destinations: destinations)
    }

    private static func wifiDropped(
        since: Date,
        destinations: Set<AlertDestination>
    ) -> Alert {
        Alert(
            id: "wifi.\(since.timeIntervalSince1970)",
            kind: .wifiDropped,
            destinations: destinations,
            title: "Wi-Fi dropped while your Mac was closed",
            body: "Agents may be stuck until it reconnects.",
            sessionID: "",
            agentPID: nil
        )
    }

    private static func destinations(
        presence: AlertPresence,
        settings: AlertSettings
    ) -> Set<AlertDestination> {
        var destinations: Set<AlertDestination> = []
        if settings.desktopAlerts { destinations.insert(.desktop) }
        if settings.phoneAlerts, settings.alwaysSendToPhone || presence.isAway {
            destinations.insert(.phone)
        }
        return destinations
    }

    private static func needsYouAlerts(
        previous: AlertSnapshot,
        current: inout AlertSnapshot,
        presence: AlertPresence,
        destinations: Set<AlertDestination>,
        settings: AlertSettings
    ) -> [Alert] {
        var alerts: [Alert] = []
        for index in current.sessions.indices {
            let state = current.sessions[index]
            guard let since = state.waitingSince,
                  let wait = state.observation.wait,
                  current.observedAt.timeIntervalSince(since) >= needsYouDelay
            else { continue }
            let before = previous.sessions.first {
                $0.observation.id == state.observation.id && $0.waitingSince == since
            }
            let crossedBefore = before != nil
                && previous.observedAt.timeIntervalSince(since) >= needsYouDelay

            if !crossedBefore {
                if !destinations.isEmpty {
                    alerts.append(needsYou(state.observation, wait: wait, since: since,
                                           destinations: destinations, settings: settings))
                }
                current.sessions[index].phoneOwed =
                    !presence.isAway && !destinations.contains(.phone)
            } else if state.phoneOwed, settings.phoneAlerts, presence.isAway {
                alerts.append(needsYou(state.observation, wait: wait, since: since,
                                       destinations: [.phone], settings: settings))
                current.sessions[index].phoneOwed = false
            }
        }
        return alerts
    }

    private static func finishedSessionAlerts(
        previous: AlertSnapshot,
        current: AlertSnapshot,
        destinations: Set<AlertDestination>,
        settings: AlertSettings
    ) -> [Alert] {
        previous.sessions.compactMap { before in
            guard let since = before.workingSince else { return nil }
            let after = current.sessions.first { $0.observation.id == before.observation.id }
            var end = previous.observedAt
            if let after {
                guard after.observation.idle else { return nil }
                end = min(max(after.observation.stateChangedAt, previous.observedAt), current.observedAt)
            }
            let worked = end.timeIntervalSince(since)
            guard worked >= finishedMinimum else { return nil }
            return finished(before.observation, since: since, worked: worked,
                            destinations: destinations, settings: settings)
        }
    }

    private static func finished(
        _ session: AlertSessionObservation,
        since: Date,
        worked: TimeInterval,
        destinations: Set<AlertDestination>,
        settings: AlertSettings
    ) -> Alert {
        var body = "Worked for \(minutes(worked)) min"
        if !settings.hideProjectNames, !session.project.isEmpty {
            body = "\(session.project) · " + body
        }
        return Alert(
            id: "finished.\(session.id).\(since.timeIntervalSince1970)",
            kind: .finished,
            destinations: destinations,
            title: "\(agentName(session.agent)) finished",
            body: body,
            sessionID: session.id,
            agentPID: session.agentPID
        )
    }

    private static func finishedHoldAlerts(
        previous: AlertSnapshot,
        current: AlertSnapshot,
        destinations: Set<AlertDestination>,
        settings: AlertSettings
    ) -> [Alert] {
        let reported = previous.reportedHolds
        let withStatus: [Alert] = current.endedHolds.compactMap { result in
            guard !reported.contains(result.hold.id) else { return nil }
            let ran = result.endedAt.timeIntervalSince(result.hold.startedAt)
            guard ran >= finishedMinimum else { return nil }
            let succeeded = result.exitStatus == 0
            let verb = succeeded ? "finished" : "failed"
            return holdAlert(
                result.hold,
                title: "\(holdName(result.hold, settings)) \(verb)",
                body: "\(succeeded ? "Succeeded" : "Failed") after \(minutes(ran)) min",
                destinations: destinations
            )
        }
        let stillKnown = Set(current.holds.map(\.id))
            .union(current.endedHolds.map(\.hold.id))
            .union(reported)
        let vanished: [Alert] = previous.holds.compactMap { hold in
            guard !stillKnown.contains(hold.id), !hold.endsAtTerminal else { return nil }
            let ran = previous.observedAt.timeIntervalSince(hold.startedAt)
            guard ran >= finishedMinimum else { return nil }
            return holdAlert(
                hold,
                title: "\(holdName(hold, settings)) finished",
                body: "Finished after \(minutes(ran)) min",
                destinations: destinations
            )
        }
        return withStatus + vanished
    }

    private static func holdName(_ hold: AlertHold, _ settings: AlertSettings) -> String {
        let program = programName(hold.label)
        return settings.hideProjectNames || program.isEmpty ? "A held command" : program
    }

    private static func programName(_ label: String) -> String {
        let words = label.split(separator: " ")
        if words.count == 2, let pid = Int32(words[1]),
           label == HoldRecord.processLabel(pid: pid) {
            return label
        }
        guard let first = words.first, !first.hasSuffix("…") else { return "" }
        return first.split(separator: "/").last.map(String.init) ?? ""
    }

    private static func holdAlert(
        _ hold: AlertHold,
        title: String,
        body: String,
        destinations: Set<AlertDestination>
    ) -> Alert {
        Alert(
            id: "finished.hold.\(hold.id)",
            kind: .finished,
            destinations: destinations,
            title: title,
            body: body,
            sessionID: hold.id,
            agentPID: nil
        )
    }

    private static func minutes(_ duration: TimeInterval) -> Int {
        Int(duration / 60)
    }

    private static func needsYou(
        _ session: AlertSessionObservation,
        wait: AlertWaitKind,
        since: Date,
        destinations: Set<AlertDestination>,
        settings: AlertSettings
    ) -> Alert {
        var body = switch wait {
        case .approval: "Waiting for your approval"
        case .answer: "Waiting for your answer"
        }
        if !settings.hideProjectNames, !session.project.isEmpty {
            body = "\(session.project) · " + body
        }
        return Alert(
            id: "needs-you.\(session.id).\(since.timeIntervalSince1970)",
            kind: .needsYou,
            destinations: destinations,
            title: "\(agentName(session.agent)) needs you",
            body: body,
            sessionID: session.id,
            agentPID: session.agentPID
        )
    }

    private static func agentName(_ tool: String) -> String {
        AgentID(rawValue: tool)?.displayName ?? "An agent"
    }
}

public enum AlertsTipPolicy {
    public static let title = "Get alerts when an agent needs you?"
    public static let detail = "Show a desktop alert after 30 seconds of waiting."

    public static func isShown(dismissed: Bool, desktopAlerts: Bool) -> Bool {
        !dismissed && !desktopAlerts
    }
}
