import AppKit
import LetItBrewAppCore
import LetItBrewCore

@MainActor
enum SessionHostActivator {
    private static let detachedServers: [(prefix: String, bundleID: String)] = [
        ("iTermServer", "com.googlecode.iterm2"),
    ]

    @discardableResult
    static func activate(agentPID: Int32) -> Bool {
        guard let app = hostApp(of: agentPID) else { return false }
        let bundleURL = app.bundleURL
        Task {
            await SessionHostActivation.bringForward(hasBundleURL: bundleURL != nil) { route in
                switch route {
                case .launchServices:
                    guard let bundleURL else { return false }
                    return await openWithLaunchServices(bundleURL)
                case .yielded:
                    NSApp.yieldActivation(to: app)
                    return app.activate(from: .current, options: .activateAllWindows)
                case .direct:
                    return app.activate(options: .activateAllWindows)
                }
            }
        }
        return true
    }

    private nonisolated static func openWithLaunchServices(_ url: URL) async -> Bool {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        configuration.addsToRecentItems = false
        configuration.promptsUserIfNeeded = false
        return await withCheckedContinuation { continuation in
            NSWorkspace.shared.openApplication(at: url, configuration: configuration) { @Sendable _, error in
                continuation.resume(returning: error == nil)
            }
        }
    }

    static func hostApp(of agentPID: Int32) -> NSRunningApplication? {
        let lineage = ProcessAncestry.lineage(of: agentPID)
        for process in lineage {
            guard let app = NSRunningApplication(processIdentifier: process.pid),
                  isCandidate(app)
            else { continue }
            return app
        }
        guard let root = lineage.last, root.parentPID == 1 else { return nil }
        if let path = ProcessAncestry.executablePath(of: root.pid),
           let bundle = ProcessAncestry.outermostAppBundle(containing: path),
           let app = runningApp(forBundleAt: bundle) {
            return app
        }
        guard let server = detachedServers.first(where: { root.name.hasPrefix($0.prefix) })
        else { return nil }
        return NSRunningApplication.runningApplications(withBundleIdentifier: server.bundleID)
            .first(where: isCandidate)
    }

    private static func runningApp(forBundleAt path: String) -> NSRunningApplication? {
        let url = URL(fileURLWithPath: path).standardizedFileURL
        let running = NSWorkspace.shared.runningApplications.filter(isCandidate)
        if let app = running.first(where: { $0.bundleURL?.standardizedFileURL == url }) {
            return app
        }
        guard let bundleID = Bundle(url: url)?.bundleIdentifier else { return nil }
        return running.first { $0.bundleIdentifier == bundleID }
    }

    private static func isCandidate(_ app: NSRunningApplication) -> Bool {
        app.activationPolicy == .regular && app != NSRunningApplication.current
    }
}
