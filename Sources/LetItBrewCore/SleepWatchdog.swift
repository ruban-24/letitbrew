import Foundation

public struct SleepWatchdogDebt: Equatable, Sendable {
    public let appPID: Int32
    public let watchdogPID: Int32
    public let watchdogStartedAt: String
    public let priorValue: Bool
    public let setAt: Date

    public init(
        appPID: Int32, watchdogPID: Int32, watchdogStartedAt: String, priorValue: Bool, setAt: Date
    ) {
        self.appPID = appPID
        self.watchdogPID = watchdogPID
        self.watchdogStartedAt = watchdogStartedAt
        self.priorValue = priorValue
        self.setAt = setAt
    }

    public static func load(from url: URL) -> SleepWatchdogDebt? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }

        var fields: [String: String] = [:]
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1)
            guard parts.count == 2 else { continue }
            fields[String(parts[0])] = String(parts[1])
        }

        guard let appPIDText = fields["app_pid"], let appPID = Int32(appPIDText), appPID > 0,
            let watchdogPIDText = fields["watchdog_pid"], let watchdogPID = Int32(watchdogPIDText),
            watchdogPID > 0,
            let watchdogStartedAt = fields["watchdog_start"], !watchdogStartedAt.isEmpty,
            let priorText = fields["prior"],
            let setAtText = fields["setAt"], let epoch = TimeInterval(setAtText)
        else { return nil }

        let priorValue: Bool
        switch priorText {
        case "0": priorValue = false
        case "1": priorValue = true
        default: return nil
        }

        return SleepWatchdogDebt(
            appPID: appPID, watchdogPID: watchdogPID, watchdogStartedAt: watchdogStartedAt,
            priorValue: priorValue, setAt: Date(timeIntervalSince1970: epoch))
    }
}

public enum SleepWatchdogDebtStatus: Equatable, Sendable {
    case none
    case unreadable
    case held(SleepWatchdogDebt)
    case orphaned(SleepWatchdogDebt)
}

public enum SleepWatchdogDebtCheck {
    public static func status(
        at leaseURL: URL,
        isWatchdogAlive: (Int32, String) -> Bool = defaultIsWatchdogAlive
    ) -> SleepWatchdogDebtStatus {
        guard FileManager.default.fileExists(atPath: leaseURL.path) else { return .none }
        guard let debt = SleepWatchdogDebt.load(from: leaseURL.appendingPathComponent("debt"))
        else { return .unreadable }
        return isWatchdogAlive(debt.watchdogPID, debt.watchdogStartedAt)
            ? .held(debt) : .orphaned(debt)
    }

    public static func defaultIsWatchdogAlive(pid: Int32, expectedStart: String) -> Bool {
        guard pid > 0, KillZeroLiveness().isAlive(pid: pid) else { return false }
        return currentProcessStartTime(pid: pid) == expectedStart
    }

    static func currentProcessStartTime(pid: Int32) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/ps")
        process.arguments = ["-o", "lstart=", "-p", String(pid)]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            var text = String(decoding: data, as: UTF8.self)
            while text.hasSuffix("\n") { text.removeLast() }
            return text.isEmpty ? nil : text
        } catch {
            return nil
        }
    }
}

public enum SleepWatchdogRepairOutcome: Equatable, Sendable {
    case nothingToRepair
    case refused(String)
    case clearedWithoutPrivilege
    case escalated(SleepSettingResult)
}

public enum SleepWatchdogRepair {
    public static func run(
        status: SleepWatchdogDebtStatus,
        live: Bool?,
        unprivilegedDelete: () -> Bool,
        escalate: () -> SleepSettingResult
    ) -> SleepWatchdogRepairOutcome {
        switch status {
        case .none:
            return .nothingToRepair

        case .held(let debt):
            return .refused(
                "Lease is held by a live watchdog (pid \(debt.watchdogPID)); nothing to repair.")

        case .orphaned(let debt):
            guard let live else {
                return .refused(
                    "Could not read the current disablesleep value, so it's unknown whether a "
                        + "restore to \(debt.priorValue ? "1" : "0") is still owed. Not touching "
                        + "anything; check `pmset -g` by hand.")
            }
            guard live == debt.priorValue else {
                return .escalated(escalate())
            }
            return unprivilegedDelete() ? .clearedWithoutPrivilege : .escalated(escalate())

        case .unreadable:
            guard let live else {
                return .refused(
                    "Could not read the current disablesleep value, so it's unknown whether this "
                        + "unreadable lease record is safe to discard. Not touching anything; "
                        + "check `pmset -g` by hand.")
            }
            guard !live else {
                return .refused(
                    "This lease record could not be read, so it's unknown whether disablesleep=1 "
                        + "is something you set or something we set and lost the record of. "
                        + "Refusing to change it automatically -- if you are sure it is safe, "
                        + "run: sudo pmset -a disablesleep 0")
            }
            return unprivilegedDelete() ? .clearedWithoutPrivilege : .escalated(escalate())
        }
    }
}

public final class OsascriptSleepWatchdog: @unchecked Sendable {
    private let flagURL: URL
    private let leaseURL: URL

    public init(
        flagURL: URL = OsascriptSleepWatchdog.defaultFlagURL,
        leaseURL: URL = OsascriptSleepWatchdog.defaultLeaseURL
    ) {
        self.flagURL = flagURL
        self.leaseURL = leaseURL
    }

    private static var applicationSupportBase: URL {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
    }

    private static let launchNonce = UUID().uuidString.prefix(8)

    public static var defaultFlagURL: URL {
        applicationSupportBase.appendingPathComponent(
            "Let It Brew/sleep-watchdog-\(launchNonce).flag", isDirectory: false)
    }

    public static var defaultLeaseURL: URL {
        applicationSupportBase.appendingPathComponent(
            "Let It Brew/sleep-watchdog.lease", isDirectory: true)
    }

    public func isFlagPresent() -> Bool {
        FileManager.default.fileExists(atPath: flagURL.path)
    }

    public func createFlag() -> Bool {
        do {
            try FileManager.default.createDirectory(
                at: flagURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: flagURL)
            return true
        } catch {
            return false
        }
    }

    public func removeFlag() -> Bool {
        do {
            try FileManager.default.removeItem(at: flagURL)
            return true
        } catch {
            let error = error as NSError
            return error.domain == NSCocoaErrorDomain && error.code == NSFileNoSuchFileError
        }
    }

    static func isUserCancelledAuthorization(stderr: String) -> Bool {
        stderr.contains("(-128)")
    }

    static func readDisabledFunction(pmsetPath: String) -> String {
        let pmset = ClaudeHooks.shellSingleQuoted(pmsetPath)
        return """
        read_disabled() {
            out=$(\(pmset) -g 2>/dev/null) || return 1
            v=$(printf '%s\\n' "$out" | awk '/SleepDisabled/{print $2; f=1; exit} END{if (!f) print 0}')
            case "$v" in
              0|1) printf '%s' "$v" ;;
            esac
          }
        """
    }

    static func watchdogLoopBody(
        flagPath: String,
        appPID: Int32,
        leasePath: String,
        pmsetPath: String = "/usr/bin/pmset",
        pollInterval: TimeInterval = 2,
        heartbeatPath: String = "/dev/null"
    ) -> String {
        let flag = ClaudeHooks.shellSingleQuoted(flagPath)
        let lease = ClaudeHooks.shellSingleQuoted(leasePath)
        let debt = ClaudeHooks.shellSingleQuoted(leasePath + "/debt")
        let debtTmp = ClaudeHooks.shellSingleQuoted(leasePath + "/debt.tmp")
        let pmset = ClaudeHooks.shellSingleQuoted(pmsetPath)
        let heartbeat = ClaudeHooks.shellSingleQuoted(heartbeatPath)
        return """
        \(readDisabledFunction(pmsetPath: pmsetPath))
          do_write() {
            \(pmset) -a disablesleep "$1" >/dev/null 2>&1
          }
          app_start=$(ps -o lstart= -p \(appPID) 2>/dev/null)
          watchdog_start=$(ps -o lstart= -p $$ 2>/dev/null)
          owned=0
          prior=
          while kill -0 \(appPID) 2>/dev/null &&
                [ -n "$app_start" ] &&
                [ "$(ps -o lstart= -p \(appPID) 2>/dev/null)" = "$app_start" ]; do
            echo . >> \(heartbeat)
            if [ -e \(flag) ]; then
              if [ "$owned" -eq 0 ]; then
                p=$(read_disabled)
                # IMPORTANT 2: every field the Swift loader requires must be
                # validated BEFORE the lease is taken and BEFORE pmset is
                # touched — a failed `date` here would otherwise commit a
                # debt with an empty setAt, which SleepWatchdogDebt.load
                # rejects, stranding the very prior value repair needs.
                # Non-emptiness alone is not enough: the loader parses setAt
                # as a TimeInterval, so a `date` on PATH that exits 0 but
                # prints something nonnumeric (broken or hostile) must be
                # rejected too, not just an empty one — reset to empty here
                # so the same "$setAt" -n check below catches both.
                setAt=$(date +%s 2>/dev/null)
                case "$setAt" in ''|*[!0-9]*) setAt= ;; esac
                if [ -n "$p" ] && [ -n "$watchdog_start" ] && [ -n "$setAt" ] && mkdir \(lease) 2>/dev/null; then
                  if printf 'app_pid=%s\\nwatchdog_pid=%s\\nwatchdog_start=%s\\nprior=%s\\nsetAt=%s\\n' \(appPID) "$$" "$watchdog_start" "$p" "$setAt" > \(debtTmp) 2>/dev/null &&
                     mv \(debtTmp) \(debt) 2>/dev/null; then
                    do_write 1
                    v=$(read_disabled)
                    if [ "$v" = "$p" ] && [ "$p" = "0" ]; then
                      rm -rf \(lease)
                    else
                      owned=1; prior=$p
                    fi
                  else
                    rm -rf \(lease)
                  fi
                fi
              fi
            elif [ "$owned" -eq 1 ]; then
              do_write "$prior"
              v=$(read_disabled)
              if [ "$v" = "$prior" ]; then
                owned=0
                rm -rf \(lease)
              fi
            fi
            sleep \(pollInterval)
          done
          if [ "$owned" -eq 1 ]; then
            do_write "$prior"
            v=$(read_disabled)
            if [ "$v" = "$prior" ]; then
              rm -rf \(lease)
              rm -f \(flag)
            fi
          else
            rm -f \(flag)
          fi
        """
    }

    static func watchdogCommand(
        flagPath: String,
        appPID: Int32,
        leasePath: String,
        pmsetPath: String = "/usr/bin/pmset",
        pollInterval: TimeInterval = 2,
        heartbeatPath: String = "/dev/null"
    ) -> String {
        let body = watchdogLoopBody(
            flagPath: flagPath, appPID: appPID, leasePath: leasePath, pmsetPath: pmsetPath,
            pollInterval: pollInterval, heartbeatPath: heartbeatPath)
        return "exec sh -c \(ClaudeHooks.shellSingleQuoted(body)) </dev/null >/dev/null 2>&1 &"
    }

    static func appleScriptEscaped(_ command: String) -> String {
        command
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }

    public func start(appPID: Int32) -> SleepSettingResult {
        guard appPID > 0 else {
            return .failed("Refusing to start the sleep watchdog for pid \(appPID).")
        }

        try? FileManager.default.createDirectory(
            at: leaseURL.deletingLastPathComponent(), withIntermediateDirectories: true)

        let command = Self.watchdogCommand(
            flagPath: flagURL.path, appPID: appPID, leasePath: leaseURL.path)
        return runAdministratorScript(command, failureFallback: "The sleep watchdog could not be started.")
    }

    static func repairCommand(
        leasePath: String, pmsetPath: String = "/usr/bin/pmset"
    ) -> String {
        let lease = ClaudeHooks.shellSingleQuoted(leasePath)
        let debt = ClaudeHooks.shellSingleQuoted(leasePath + "/debt")
        let pmset = ClaudeHooks.shellSingleQuoted(pmsetPath)
        return """
        \(readDisabledFunction(pmsetPath: pmsetPath))
        watchdog_alive() {
            kill -0 "$1" 2>/dev/null && [ "$(ps -o lstart= -p "$1" 2>/dev/null)" = "$2" ]
          }
        live=$(read_disabled)
        if [ -z "$live" ]; then
          echo 'letitbrew repair: could not read pmset -g; disablesleep state is unknown. Refusing to touch anything.' >&2
          exit 1
        fi
        watchdog_pid=
        watchdog_start=
        prior=
        if [ -f \(debt) ]; then
          while IFS='=' read -r field_key field_value || [ -n "$field_key" ]; do
            case "$field_key" in
              watchdog_pid) watchdog_pid=$field_value ;;
              watchdog_start) watchdog_start=$field_value ;;
              prior) prior=$field_value ;;
            esac
          done < \(debt)
        fi
        case "$watchdog_pid" in ''|*[!0-9]*) watchdog_pid= ;; esac
        [ -n "$watchdog_pid" ] && [ "$watchdog_pid" -eq 0 ] && watchdog_pid=
        case "$prior" in 0|1) ;; *) prior= ;; esac
        if [ -n "$watchdog_pid" ] && [ -n "$watchdog_start" ] && [ -n "$prior" ]; then
          if watchdog_alive "$watchdog_pid" "$watchdog_start"; then
            echo "letitbrew repair: lease is held by a live watchdog (pid $watchdog_pid); refusing -- it is in use." >&2
            exit 1
          fi
          if [ "$live" = "$prior" ]; then
            rm -rf \(lease)
            exit 0
          fi
          \(pmset) -a disablesleep "$prior" >/dev/null 2>&1
          v=$(read_disabled)
          if [ -z "$v" ] || [ "$v" != "$prior" ]; then
            echo 'letitbrew repair: could not confirm the disablesleep restore to the recorded prior value; leaving the lease in place.' >&2
            exit 1
          fi
          rm -rf \(lease)
          exit 0
        fi
        if [ "$live" = "0" ]; then
          rm -rf \(lease)
          exit 0
        fi
        echo 'letitbrew repair: this lease record could not be read, so it is unknown whether disablesleep=1 is something you set or something we set and lost the record of. Refusing to change it automatically -- if you are sure it is safe, run: sudo pmset -a disablesleep 0' >&2
        exit 1
        """
    }

    public func repairOrphanedLease() -> SleepSettingResult {
        let command = Self.repairCommand(leasePath: leaseURL.path)
        return runAdministratorScript(command, failureFallback: "The lease could not be repaired.")
    }

    private func runAdministratorScript(_ command: String, failureFallback: String) -> SleepSettingResult {
        let script = "do shell script \"\(Self.appleScriptEscaped(command))\" "
            + "with administrator privileges"

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        process.standardOutput = Pipe()
        let errorPipe = Pipe()
        process.standardError = errorPipe

        do {
            try process.run()
            let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            if process.terminationStatus == 0 { return .applied }

            let stderr = String(decoding: errorData, as: UTF8.self)
            if Self.isUserCancelledAuthorization(stderr: stderr) { return .cancelled }
            let trimmed = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            return .failed(trimmed.isEmpty ? failureFallback : trimmed)
        } catch {
            return .failed("Could not run the command.")
        }
    }
}
