import Foundation

public enum AutomaticHookMutationDecision: Equatable, Sendable {
    case eligible
    case actionNeeded(details: [String])

    public var isEligible: Bool {
        if case .eligible = self { return true }
        return false
    }
}

public enum AutomaticHookMutationPolicy {
    public static func evaluate(appBundleURL: URL) -> AutomaticHookMutationDecision {
        let bundle = appBundleURL.resolvingSymlinksInPath().standardizedFileURL
        let applications = URL(fileURLWithPath: "/Applications", isDirectory: true)
            .standardizedFileURL
        guard bundle.pathExtension.lowercased() == "app",
              bundle.deletingLastPathComponent() == applications
        else {
            return .actionNeeded(details: [
                "Snoozy can connect agents automatically after it is installed in /Applications.",
                "Move the app there, reopen it, then choose Refresh Connections.",
            ])
        }
        return .eligible
    }
}
