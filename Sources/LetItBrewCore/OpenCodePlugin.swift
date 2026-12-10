import Foundation

public enum OpenCodePlugin {
    public static let marker = "__letitbrew_opencode_plugin"

    private static let reportKey = "plugin"

    public static func pluginURL(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> URL {
        let configDirectory = environment["OPENCODE_CONFIG_DIR"].map(URL.init(fileURLWithPath:))
            ?? home.appendingPathComponent(".config/opencode", isDirectory: true)
        return configDirectory
            .appendingPathComponent("plugins", isDirectory: true)
            .appendingPathComponent("letitbrew.js")
    }

    public struct RelativeCLIPath: Error, Equatable {
        public let cliPath: String
        public init(_ cliPath: String) { self.cliPath = cliPath }
    }

    public struct UnownedExistingFile: Error, Equatable {
        public init() {}
    }

    private static func generatedPlugin(cliPath: String) throws -> Data {
        guard cliPath.hasPrefix("/") else { throw RelativeCLIPath(cliPath) }
        let encodedPath = try JSONEncoder().encode(cliPath)
        let pathLiteral = String(decoding: encodedPath, as: UTF8.self)
        let source = """
        // \(marker)
        const cli = \(pathLiteral)

        const emit = async (eventName, sessionID, cwd) => {
          if (!sessionID) return
          try {
            const child = Bun.spawn([cli, "hook", "opencode", eventName], {
              stdin: "pipe",
              stdout: "ignore",
              stderr: "ignore",
            })
            child.stdin.write(JSON.stringify({
              session_id: sessionID,
              cwd,
              hook_event_name: eventName,
            }))
            child.stdin.end()
            const timeout = setTimeout(() => child.kill(), 1000)
            try {
              await child.exited
            } finally {
              clearTimeout(timeout)
            }
          } catch {}
        }

        export const LetItBrew = async ({ directory }) => ({
          event: async ({ event }) => {
            try {
              const properties = event?.properties ?? {}
              const info = properties.info ?? {}
              const sessionID = properties.sessionID ?? properties.sessionId ?? info.id
              const cwd = info.directory ?? directory
              if (event?.type === "session.created") await emit("SessionStart", sessionID, cwd)
              if (event?.type === "session.status") {
                const status = properties.status?.type ?? properties.status
                if (status === "busy" || status === "retry") {
                  await emit("UserPromptSubmit", sessionID, cwd)
                }
                if (status === "idle") await emit("Stop", sessionID, cwd)
              }
              if (event?.type === "session.idle") await emit("Stop", sessionID, cwd)
              if (event?.type === "session.deleted") await emit("SessionEnd", sessionID, cwd)
              if (
                event?.type === "permission.updated" ||
                event?.type === "permission.asked" ||
                event?.type === "permission.v2.asked"
              ) {
                await emit("PermissionRequest", sessionID, cwd)
              }
              if (
                event?.type === "permission.replied" ||
                event?.type === "permission.v2.replied"
              ) {
                await emit("UserInputResolved", sessionID, cwd)
              }
              if (event?.type === "question.asked") {
                await emit("UserInputRequested", sessionID, cwd)
              }
              if (
                event?.type === "question.replied" ||
                event?.type === "question.rejected"
              ) {
                await emit("UserInputResolved", sessionID, cwd)
              }
            } catch {}
          },
        })
        """
        return Data(source.utf8)
    }

    private static func isOwned(_ data: Data) -> Bool {
        guard let source = String(data: data, encoding: .utf8) else { return false }
        let firstLine: Substring
        if let newline = source.firstIndex(of: "\n") {
            firstLine = source[..<newline]
        } else {
            firstLine = source[...]
        }
        return firstLine == "// \(marker)"
    }

    public static func install(into data: Data?, cliPath: String) throws -> Data {
        if let data, !isOwned(data) { throw UnownedExistingFile() }
        return try generatedPlugin(cliPath: cliPath)
    }

    public static func remove(from data: Data?) throws -> Data? {
        guard let data, isOwned(data) else { throw UnownedExistingFile() }
        return nil
    }

    public static func report(for data: Data?, cliPath: String) -> HookInstallReport {
        guard let data, isOwned(data) else { return HookInstallReport() }
        guard let expected = try? generatedPlugin(cliPath: cliPath), data == expected else {
            var report = HookInstallReport()
            report.stale = [reportKey]
            return report
        }
        var report = HookInstallReport()
        report.healthy = [reportKey]
        return report
    }
}
