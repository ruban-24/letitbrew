public enum SessionSpeech {
    public static func session(_ session: MenuSessionPresentation, shortID: String) -> String {
        let time = session.isWaiting
            ? session.waitingTime.map { "waiting for \($0.spoken)" }
            : "active for \(session.activeTime.spoken)"
        return [
            session.project,
            session.toolName,
            "ID \(shortID.map(String.init).joined(separator: " "))",
            session.stateText,
            time,
        ].compactMap { $0 }.joined(separator: ", ")
    }

    public static func openControl(_ session: MenuSessionPresentation, shortID: String) -> String {
        let label = self.session(session, shortID: shortID)
        return session.agentPID == nil ? "Show details, \(label), terminal unavailable" : label
    }

    public static func stopTracking(_ session: MenuSessionPresentation, shortID: String) -> String {
        "Stop tracking, \(self.session(session, shortID: shortID))"
    }

    public static func folder(project: String, path: String, count: Int, repeats: Bool) -> String {
        [project, repeats ? path : nil, "\(count) session\(count == 1 ? "" : "s")"]
            .compactMap { $0 }
            .joined(separator: ", ")
    }
}

public enum SessionActivationPolicy {
    public static func agentPID(
        for pressed: MenuSessionPresentation,
        in latest: [MenuSessionPresentation]
    ) -> Int32? {
        guard let current = latest.first(where: { $0.id == pressed.id && $0.toolID == pressed.toolID }),
              current.agentPID == pressed.agentPID
        else { return nil }
        return current.agentPID
    }
}
