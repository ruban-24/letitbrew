public struct SessionHostActivationRequest: Equatable, Sendable {
    public var fromLetItBrew: Bool
    public var allWindows: Bool
}

public enum SessionHostActivation {
    static let requests = [
        SessionHostActivationRequest(fromLetItBrew: true, allWindows: true),
        SessionHostActivationRequest(fromLetItBrew: false, allWindows: true),
    ]

    public static func bringForward(_ send: (SessionHostActivationRequest) -> Bool) -> Bool {
        requests.contains(where: send)
    }
}
