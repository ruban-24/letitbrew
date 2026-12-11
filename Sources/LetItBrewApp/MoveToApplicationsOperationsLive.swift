import AppKit
import Darwin
import LetItBrewAppCore
import os

struct MoveToApplicationsOperationsLive: MoveToApplicationsOperations {
    private static let logger = Logger(subsystem: "com.ruban24.snoozy", category: "move-to-applications")

    private static let ejectAfterQuitScript = """
    while /bin/kill -0 "$1" 2>/dev/null; do /bin/sleep 0.2; done
    for attempt in 1 2 3 4 5; do /usr/bin/hdiutil detach "$2" && exit 0; /bin/sleep 1; done
    exit 1
    """

    static func currentPlan() -> MoveToApplicationsPlan {
        let app = originalLocation(of: Bundle.main.bundleURL)
        let info = BoundedProcessRunner.run(
            executableURL: URL(fileURLWithPath: "/usr/bin/hdiutil"),
            arguments: ["info", "-plist"],
            timeout: 10
        )
        let mountPoints = info.succeeded
            ? MoveToApplicationsPlan.diskImageMountPoints(hdiutilInfo: info.output)
            : []
        let plan = MoveToApplicationsPlan.make(app: app, diskImageMountPoints: mountPoints)
        logger.notice("Move to Applications from \(app.path, privacy: .public): \(String(describing: plan.screen), privacy: .public)")
        return plan
    }

    private static func originalLocation(of url: URL) -> URL {
        guard let security = dlopen("/System/Library/Frameworks/Security.framework/Security", RTLD_LAZY) else {
            return url
        }
        defer { dlclose(security) }
        typealias IsTranslocated = @convention(c) (
            CFURL, UnsafeMutablePointer<Bool>, UnsafeMutablePointer<Unmanaged<CFError>?>?
        ) -> Bool
        typealias OriginalPath = @convention(c) (
            CFURL, UnsafeMutablePointer<Unmanaged<CFError>?>?
        ) -> Unmanaged<CFURL>?
        guard let isTranslocatedSymbol = dlsym(security, "SecTranslocateIsTranslocatedURL"),
              let originalPathSymbol = dlsym(security, "SecTranslocateCreateOriginalPathForURL")
        else { return url }
        let isTranslocated = unsafeBitCast(isTranslocatedSymbol, to: IsTranslocated.self)
        let originalPath = unsafeBitCast(originalPathSymbol, to: OriginalPath.self)
        var translocated = false
        guard isTranslocated(url as CFURL, &translocated, nil), translocated,
              let original = originalPath(url as CFURL, nil)?.takeRetainedValue()
        else { return url }
        return original as URL
    }

    func itemExists(at url: URL) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: url.path)) != nil
    }

    func appIsRunning(at url: URL) -> Bool {
        let target = url.resolvingSymlinksInPath().standardizedFileURL.path
        return NSWorkspace.shared.runningApplications.contains {
            $0.bundleURL?.resolvingSymlinksInPath().standardizedFileURL.path == target
        }
    }

    func copyApp(from source: URL, to destination: URL) throws {
        try run("/usr/bin/ditto", ["--noqtn", source.path, destination.path], timeout: 300)
        try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", destination.path], timeout: 60)
    }

    private func run(_ executable: String, _ arguments: [String], timeout: TimeInterval) throws {
        let result = BoundedProcessRunner.run(
            executableURL: URL(fileURLWithPath: executable),
            arguments: arguments,
            timeout: timeout
        )
        guard result.succeeded else {
            Self.logger.error("\(executable, privacy: .public) failed: status \(result.status), timed out \(result.timedOut), \(String(decoding: result.output.suffix(2_048), as: UTF8.self), privacy: .public)")
            throw CocoaError(.fileWriteUnknown)
        }
    }

    func trashItem(at url: URL) throws {
        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
    }

    func moveItem(from source: URL, to destination: URL) throws {
        try FileManager.default.moveItem(at: source, to: destination)
    }

    func removeItem(at url: URL) {
        guard itemExists(at: url) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    func openApp(at url: URL) async throws {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.activates = true
        let app = try await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
        for _ in 0..<100 where !app.isFinishedLaunching && !app.isTerminated {
            try await Task.sleep(for: .milliseconds(100))
        }
        guard !app.isTerminated else {
            Self.logger.error("The copy in Applications quit while opening.")
            throw CocoaError(.executableLoad)
        }
    }

    func detachVolumeWhenThisCopyQuits(_ volume: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", Self.ejectAfterQuitScript, "snoozy-eject", String(getpid()), volume.path]
        process.currentDirectoryURL = URL(fileURLWithPath: "/", isDirectory: true)
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
    }
}
