public enum SessionHostActivation {
    public enum Route: Equatable, Sendable {
        case launchServices
        case yielded
        case direct
    }

    @MainActor
    public static func bringForward(
        hasBundleURL: Bool,
        _ attempt: (Route) async -> Bool
    ) async -> Bool {
        let routes: [Route] = hasBundleURL ? [.launchServices, .yielded, .direct] : [.yielded, .direct]
        for route in routes where await attempt(route) {
            return true
        }
        return false
    }
}
