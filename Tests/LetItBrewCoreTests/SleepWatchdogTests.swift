import Testing
import Foundation
import Darwin
@testable import LetItBrewCore

@Test func watchdogCommandWatchesTheAppPID() {
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 4242, leasePath: "/tmp/lease")
    #expect(command.contains("kill -0 4242"))
}

@Test func watchdogCommandIsBackgroundedAndDetached() {
    let command = OsascriptSleepWatchdog.watchdogCommand(
        flagPath: "/tmp/flag", appPID: 1, leasePath: "/tmp/lease")
    #expect(command.hasSuffix("&"))
    #expect(command.contains("</dev/null"))
}

@Test func appleScriptEscapingProtectsQuotesAndBackslashes() {
    #expect(OsascriptSleepWatchdog.appleScriptEscaped(#"say "hi""#) == #"say \"hi\""#)
    #expect(OsascriptSleepWatchdog.appleScriptEscaped(#"a\b"#) == #"a\\b"#)
    #expect(OsascriptSleepWatchdog.appleScriptEscaped(#"\""#) == #"\\\""#)
}

@Test func appleScriptComposedScriptRoundTripsToTheOriginalCommand() throws {
    let original = OsascriptSleepWatchdog.watchdogCommand(
        flagPath: "/tmp/o'brien \"x\" `cmd`/flag", appPID: 99, leasePath: "/tmp/l ease")
    let escaped = OsascriptSleepWatchdog.appleScriptEscaped(original)
    let composed = "do shell script \"\(escaped)\" with administrator privileges"

    let prefix = "do shell script \""
    let suffix = "\" with administrator privileges"
    #expect(composed.hasPrefix(prefix))
    #expect(composed.hasSuffix(suffix))
    let inner = String(composed.dropFirst(prefix.count).dropLast(suffix.count))
    let unescaped = inner
        .replacingOccurrences(of: "\\\"", with: "\"")
        .replacingOccurrences(of: "\\\\", with: "\\")
    #expect(unescaped == original)
}

@Test func watchdogCommandSingleQuotesEveryFlagPathOccurrence() {
    let nasty = "/tmp/o'brien \"x\" `cmd` \\slash\nline/flag"
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: nasty, appPID: 1, leasePath: "/tmp/lease")
    let quoted = ClaudeHooks.shellSingleQuoted(nasty)
    let occurrences = command.components(separatedBy: quoted).count - 1
    #expect(occurrences == 3)
}

@Test func watchdogCommandSingleQuotesEveryLeasePathOccurrence() {
    let nasty = "/tmp/l'ease \"x\" `cmd` \\slash\nline/lease"
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 1, leasePath: nasty)
    let leaseQuoted = ClaudeHooks.shellSingleQuoted(nasty)
    let debtQuoted = ClaudeHooks.shellSingleQuoted(nasty + "/debt")
    let debtTmpQuoted = ClaudeHooks.shellSingleQuoted(nasty + "/debt.tmp")
    #expect(command.components(separatedBy: leaseQuoted).count - 1 == 5)
    #expect(command.components(separatedBy: debtQuoted).count - 1 == 1)
    #expect(command.components(separatedBy: debtTmpQuoted).count - 1 == 2)
}

@Test func watchdogCommandCapturesThePriorValueBeforeEngaging() {
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 1, leasePath: "/tmp/lease")
    #expect(command.contains("p=$(read_disabled)"))
    #expect(command.contains("owned=1; prior=$p"))
}

@Test func watchdogCommandNeverRestoresToAHardcodedZero() {
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 1, leasePath: "/tmp/lease")
    let restoreCalls = command.components(separatedBy: #"do_write "$prior""#).count - 1
    #expect(restoreCalls == 2)
    #expect(!command.contains("do_write 0"))
}

@Test func watchdogCommandOnlyEverAttemptsOneEngageCallPerRisingEdge() {
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 1, leasePath: "/tmp/lease")
    #expect(command.components(separatedBy: "do_write 1").count - 1 == 1)
    #expect(command.contains(#"if [ "$owned" -eq 0 ]; then"#))
}

@Test func watchdogCommandGuardsTheMidLoopReleaseOnOwnership() {
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 1, leasePath: "/tmp/lease")
    #expect(command.contains(#"elif [ "$owned" -eq 1 ]; then"#))
}

@Test func watchdogCommandExitPathGuardsRestoreOnOwnershipAfterTheLoopEnds() throws {
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 1, leasePath: "/tmp/lease")
    let doneRange = try #require(command.range(of: "done"))
    let afterLoop = command[doneRange.upperBound...]
    #expect(afterLoop.contains(#"if [ "$owned" -eq 1 ]; then"#))
    #expect(afterLoop.contains(#"do_write "$prior""#))
}

@Test func watchdogCommandWritesTheDebtRecordBeforeEngagingPmset() throws {
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 1, leasePath: "/tmp/lease")
    let debtWriteRange = try #require(command.range(of: "mv "))
    let engageRange = try #require(command.range(of: "do_write 1"))
    #expect(debtWriteRange.upperBound < engageRange.lowerBound)
}

@Test func watchdogCommandBindsAppLivenessToPidAndStartTimeNotBareKillZero() {
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 4242, leasePath: "/tmp/lease")
    let startTimeReads = command.components(separatedBy: "ps -o lstart= -p 4242").count - 1
    #expect(startTimeReads == 2)
    #expect(command.contains(#"[ "$(ps -o lstart= -p 4242 2>/dev/null)" = "$app_start" ]"#))
}

@Test func watchdogCommandTakesAnAtomicExclusiveLeaseBeforeWritingAnyDebt() throws {
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 1, leasePath: "/tmp/lease")
    #expect(command.components(separatedBy: "mkdir ").count - 1 == 1)
    let mkdirRange = try #require(command.range(of: "mkdir "))
    let debtWriteRange = try #require(command.range(of: "printf 'app_pid=%s"))
    #expect(mkdirRange.upperBound < debtWriteRange.lowerBound)
    #expect(command.contains("&& mkdir"))
}

@Test func watchdogCommandRecordsTheWatchdogsOwnIdentityNotOnlyTheAppsPid() {
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 4242, leasePath: "/tmp/lease")
    #expect(command.contains("watchdog_start=$(ps -o lstart= -p $$ 2>/dev/null)"))
    #expect(command.contains("watchdog_pid=%s"))
    #expect(command.contains(#""$$" "$watchdog_start""#))
}

@Test func readDisabledChecksPmsetsExitStatusRatherThanInferringFromEmptyOutput() {
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 1, leasePath: "/tmp/lease")
    #expect(command.contains(#"out=$('/usr/bin/pmset' -g 2>/dev/null) || return 1"#))
}

@Test func readDisabledOnlyEverPrintsZeroOrOneNeverGuessingOnAnUnexpectedValue() {
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 1, leasePath: "/tmp/lease")
    #expect(command.contains(#"case "$v" in"#))
    #expect(command.contains("0|1) printf '%s' \"$v\" ;;"))
}

@Test func engageOnlyReleasesWhenTheReadBackMatchesPriorAndPriorWasZero() throws {
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 1, leasePath: "/tmp/lease")
    let ifRange = try #require(
        command.range(of: #"if [ "$v" = "$p" ] && [ "$p" = "0" ]; then"#))
    let after = command[ifRange.upperBound...]
    #expect(after.contains("rm -rf"))
    #expect(after.contains("owned=1; prior=$p"))
    #expect(!command.contains(#"if [ "$v" = "0" ]"#))
}

@Test func watchdogCommandValidatesSetAtBeforeMkdirAndBeforeCommittingTheDebt() throws {
    let command = OsascriptSleepWatchdog.watchdogLoopBody(
        flagPath: "/tmp/flag", appPID: 1, leasePath: "/tmp/lease")
    #expect(command.contains(#"setAt=$(date +%s 2>/dev/null)"#))
    #expect(command.contains(#"[ -n "$setAt" ] && mkdir"#))
    #expect(command.contains(#"[ -n "$watchdog_start" ]"#))
    let setAtCaptureRange = try #require(command.range(of: #"setAt=$(date +%s"#))
    let mkdirRange = try #require(command.range(of: "mkdir "))
    let debtWriteRange = try #require(command.range(of: "printf 'app_pid=%s"))
    #expect(setAtCaptureRange.upperBound < mkdirRange.lowerBound)
    #expect(mkdirRange.upperBound < debtWriteRange.lowerBound)
    #expect(!command.contains(#""$p" "$(date +%s)""#))
    let sanitizeRange = try #require(
        command.range(of: #"case "$setAt" in ''|*[!0-9]*) setAt= ;; esac"#))
    #expect(setAtCaptureRange.upperBound < sanitizeRange.lowerBound)
    #expect(sanitizeRange.upperBound < mkdirRange.lowerBound)
}

@Test func harnessRefusesToEngageWhenDateFailsNeverCommittingAnUnvalidatedDebt() throws {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("letitbrew-watchdog-harness-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let fakeBin = dir.appendingPathComponent("fakebin")
    try FileManager.default.createDirectory(at: fakeBin, withIntermediateDirectories: true)
    let fakeDate = fakeBin.appendingPathComponent("date")
    try "#!/bin/sh\nexit 1\n".write(to: fakeDate, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes(
        [.posixPermissions: 0o755], ofItemAtPath: fakeDate.path)

    let realPath = ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin"
    let ctx = try makeHarness(dir: dir, environment: ["PATH": "\(fakeBin.path):\(realPath)"])
    defer { ctx.cleanup() }

    try Data().write(to: ctx.flagURL)
    try expectNoActionAfterSeveralCycles(ctx)
    #expect(!FileManager.default.fileExists(atPath: ctx.leaseURL.path))

    ctx.child.terminate()
    waitForExit(ctx.harness)
}

@Test func harnessRefusesToEngageWhenDateOutputsNonnumericTextNeverCommittingAnUnparseableSetAt() throws {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("letitbrew-watchdog-harness-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let fakeBin = dir.appendingPathComponent("fakebin")
    try FileManager.default.createDirectory(at: fakeBin, withIntermediateDirectories: true)
    let fakeDate = fakeBin.appendingPathComponent("date")
    try "#!/bin/sh\necho not-a-timestamp\nexit 0\n".write(to: fakeDate, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes(
        [.posixPermissions: 0o755], ofItemAtPath: fakeDate.path)

    let realPath = ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin"
    let ctx = try makeHarness(dir: dir, environment: ["PATH": "\(fakeBin.path):\(realPath)"])
    defer { ctx.cleanup() }

    try Data().write(to: ctx.flagURL)
    try expectNoActionAfterSeveralCycles(ctx)
    #expect(!FileManager.default.fileExists(atPath: ctx.leaseURL.path))

    ctx.child.terminate()
    waitForExit(ctx.harness)
}

@Test func classifiesTheCanonicalCancellationCode() {
    #expect(OsascriptSleepWatchdog.isUserCancelledAuthorization(
        stderr: "123:45: execution error: User canceled. (-128)"))
}

@Test func doesNotClassifyFreeTextCancelMentionsAsCancellation() {
    #expect(!OsascriptSleepWatchdog.isUserCancelledAuthorization(
        stderr: "pmset: operation cancelled due to a permissions error"))
    #expect(!OsascriptSleepWatchdog.isUserCancelledAuthorization(
        stderr: "some unrelated failure with code -128 but no parentheses"))
}

@Test func startRejectsNonPositivePidsWithoutTouchingOsascript() {
    let watchdog = OsascriptSleepWatchdog(
        flagURL: FileManager.default.temporaryDirectory
            .appendingPathComponent("unused-flag-\(UUID().uuidString)"),
        leaseURL: FileManager.default.temporaryDirectory
            .appendingPathComponent("unused-lease-\(UUID().uuidString)"))

    for pid: Int32 in [0, -1, -7] {
        switch watchdog.start(appPID: pid) {
        case .failed: break
        case .applied, .cancelled:
            Issue.record("pid \(pid) should have been rejected before touching osascript")
        }
    }
}

@Test func defaultFlagURLIsStableWithinAProcessButNoLongerAFixedName() {
    let first = OsascriptSleepWatchdog.defaultFlagURL
    let second = OsascriptSleepWatchdog.defaultFlagURL
    #expect(first == second)
    #expect(first.lastPathComponent != "sleep-watchdog.flag")
    #expect(first.lastPathComponent.hasSuffix(".flag"))
}

@Test func defaultLeaseURLIsFixedSoALaterRunCanFindIt() {
    let first = OsascriptSleepWatchdog.defaultLeaseURL
    let second = OsascriptSleepWatchdog.defaultLeaseURL
    #expect(first == second)
    #expect(first.lastPathComponent == "sleep-watchdog.lease")
}

@Test func flagLifecycleCreatesAndRemoves() {
    let flag = FileManager.default.temporaryDirectory
        .appendingPathComponent("letitbrew-flag-\(UUID().uuidString)/flag")
    let watchdog = OsascriptSleepWatchdog(flagURL: flag)
    defer { try? FileManager.default.removeItem(at: flag.deletingLastPathComponent()) }

    #expect(!watchdog.isFlagPresent())
    #expect(watchdog.createFlag())
    #expect(watchdog.isFlagPresent())
    #expect(watchdog.removeFlag())
    #expect(!watchdog.isFlagPresent())
}

@Test func removeFlagReportsFailureWhenTheFlagSurvivesRemoval() throws {
    let flag = FileManager.default.temporaryDirectory
        .appendingPathComponent("letitbrew-flag-\(UUID().uuidString)")
    try Data().write(to: flag)
    func chflags(_ args: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/chflags")
        process.arguments = args
        try? process.run()
        process.waitUntilExit()
    }
    chflags(["uchg", flag.path])
    defer {
        chflags(["nouchg", flag.path])
        try? FileManager.default.removeItem(at: flag)
    }

    let watchdog = OsascriptSleepWatchdog(flagURL: flag)
    #expect(watchdog.isFlagPresent())
    #expect(!watchdog.removeFlag())
    #expect(watchdog.isFlagPresent())
}

@Test func removeFlagTreatsAnInaccessibleStatAsFailureNotAsAbsence() throws {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("letitbrew-flag-locked-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let flag = dir.appendingPathComponent("flag")
    try Data().write(to: flag)

    try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: dir.path)
    defer {
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path)
        try? FileManager.default.removeItem(at: dir)
    }

    let watchdog = OsascriptSleepWatchdog(flagURL: flag)
    #expect(!watchdog.removeFlag())
}

@Test func createFlagIsIdempotent() {
    let flag = FileManager.default.temporaryDirectory
        .appendingPathComponent("letitbrew-flag-\(UUID().uuidString)/flag")
    let watchdog = OsascriptSleepWatchdog(flagURL: flag)
    defer { try? FileManager.default.removeItem(at: flag.deletingLastPathComponent()) }

    #expect(watchdog.createFlag())
    #expect(watchdog.createFlag())
    #expect(watchdog.isFlagPresent())
}

private let sampleDebtText =
    "app_pid=4242\nwatchdog_pid=55\nwatchdog_start=Thu Jan  1 00:00:00 1970\nprior=1\nsetAt=1700000000\n"

@Test func debtRoundTripsThroughTheOnDiskMarkerFormat() throws {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("debt-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: url) }
    try sampleDebtText.write(to: url, atomically: true, encoding: .utf8)

    let debt = try #require(SleepWatchdogDebt.load(from: url))
    #expect(debt.appPID == 4242)
    #expect(debt.watchdogPID == 55)
    #expect(debt.watchdogStartedAt == "Thu Jan  1 00:00:00 1970")
    #expect(debt.priorValue == true)
    #expect(debt.setAt == Date(timeIntervalSince1970: 1_700_000_000))
}

@Test func debtFailsClosedOnAMissingFile() {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("missing-\(UUID().uuidString)")
    #expect(SleepWatchdogDebt.load(from: url) == nil)
}

@Test func debtFailsClosedOnAMalformedPriorValue() throws {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("debt-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: url) }
    let text = sampleDebtText.replacingOccurrences(of: "prior=1", with: "prior=maybe")
    try text.write(to: url, atomically: true, encoding: .utf8)
    #expect(SleepWatchdogDebt.load(from: url) == nil)
}

@Test func debtFailsClosedOnAMissingField() throws {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("debt-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: url) }
    try "app_pid=1\nprior=0\n".write(to: url, atomically: true, encoding: .utf8)
    #expect(SleepWatchdogDebt.load(from: url) == nil)
}

@Test func debtFailsClosedOnANonPositiveAppPID() throws {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("debt-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: url) }
    let text = sampleDebtText.replacingOccurrences(of: "app_pid=4242", with: "app_pid=0")
    try text.write(to: url, atomically: true, encoding: .utf8)
    #expect(SleepWatchdogDebt.load(from: url) == nil)
}

@Test func debtFailsClosedOnANonPositiveWatchdogPID() throws {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("debt-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: url) }
    let text = sampleDebtText.replacingOccurrences(of: "watchdog_pid=55", with: "watchdog_pid=-3")
    try text.write(to: url, atomically: true, encoding: .utf8)
    #expect(SleepWatchdogDebt.load(from: url) == nil)
}

@Test func debtStatusIsNoneWithoutALeaseOnDisk() {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("missing-\(UUID().uuidString)")
    #expect(SleepWatchdogDebtCheck.status(at: url, isWatchdogAlive: { _, _ in true }) == .none)
}

@Test func debtStatusIsUnreadableWhenTheLeaseExistsButTheRecordDoesNot() throws {
    let leaseURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("lease-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: leaseURL, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: leaseURL) }

    let status = SleepWatchdogDebtCheck.status(at: leaseURL, isWatchdogAlive: { _, _ in true })
    #expect(status == .unreadable)
}

@Test func debtStatusIsUnreadableWhenTheRecordIsMalformed() throws {
    let leaseURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("lease-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: leaseURL, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: leaseURL) }
    try "garbage, not key=value at all".write(
        to: leaseURL.appendingPathComponent("debt"), atomically: true, encoding: .utf8)

    let status = SleepWatchdogDebtCheck.status(at: leaseURL, isWatchdogAlive: { _, _ in true })
    #expect(status == .unreadable)
}

@Test func debtStatusIsHeldWhenTheWatchdogIdentityMatches() throws {
    let leaseURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("lease-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: leaseURL, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: leaseURL) }
    try sampleDebtText.write(
        to: leaseURL.appendingPathComponent("debt"), atomically: true, encoding: .utf8)

    let status = SleepWatchdogDebtCheck.status(
        at: leaseURL,
        isWatchdogAlive: { pid, start in pid == 55 && start == "Thu Jan  1 00:00:00 1970" })
    guard case .held(let debt) = status else {
        Issue.record("expected .held, got \(status)")
        return
    }
    #expect(debt.watchdogPID == 55)
}

@Test func debtStatusIsOrphanedWhenTheWatchdogIdentityDoesNotMatch() throws {
    let leaseURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("lease-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: leaseURL, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: leaseURL) }
    try sampleDebtText.write(
        to: leaseURL.appendingPathComponent("debt"), atomically: true, encoding: .utf8)

    let status = SleepWatchdogDebtCheck.status(at: leaseURL, isWatchdogAlive: { _, _ in false })
    guard case .orphaned(let debt) = status else {
        Issue.record("expected .orphaned, got \(status)")
        return
    }
    #expect(debt.watchdogPID == 55)
}

@Test func defaultIsWatchdogAliveRejectsNonPositivePids() {
    #expect(!SleepWatchdogDebtCheck.defaultIsWatchdogAlive(pid: 0, expectedStart: "anything"))
    #expect(!SleepWatchdogDebtCheck.defaultIsWatchdogAlive(pid: -1, expectedStart: "anything"))
}

@Test func defaultIsWatchdogAliveMatchesTheRealCurrentProcess() {
    let pid = getpid()
    guard let start = SleepWatchdogDebtCheck.currentProcessStartTime(pid: pid) else {
        Issue.record("could not read this process's own start time via ps")
        return
    }
    #expect(SleepWatchdogDebtCheck.defaultIsWatchdogAlive(pid: pid, expectedStart: start))
    #expect(!SleepWatchdogDebtCheck.defaultIsWatchdogAlive(pid: pid, expectedStart: "not the real start time"))
}

private struct PMSetStub {
    let scriptURL: URL
    let logURL: URL
    let stateURL: URL
    let failURL: URL
    let unreadableURL: URL
    let failOnCallURL: URL
    let forceZeroOnCallURL: URL

    static func make(in dir: URL) throws -> PMSetStub {
        let scriptURL = dir.appendingPathComponent("pmset-stub.sh")
        let logURL = dir.appendingPathComponent("log")
        let stateURL = dir.appendingPathComponent("state")
        let failURL = dir.appendingPathComponent("fail")
        let unreadableURL = dir.appendingPathComponent("unreadable")
        let failOnCallURL = dir.appendingPathComponent("fail-on-call")
        let forceZeroOnCallURL = dir.appendingPathComponent("force-zero-on-call")
        let callCountURL = dir.appendingPathComponent("call-count")
        let script = """
            #!/bin/sh
            if [ "$1" = "-g" ]; then
              n=$(( $(cat '\(callCountURL.path)' 2>/dev/null || echo 0) + 1 ))
              echo "$n" > '\(callCountURL.path)'
              if [ -e '\(unreadableURL.path)' ]; then exit 1; fi
              target=$(cat '\(failOnCallURL.path)' 2>/dev/null)
              if [ -n "$target" ] && [ "$n" = "$target" ]; then exit 1; fi
              zeroTarget=$(cat '\(forceZeroOnCallURL.path)' 2>/dev/null)
              if [ -n "$zeroTarget" ] && [ "$n" = "$zeroTarget" ]; then exit 0; fi
              v=$(cat '\(stateURL.path)' 2>/dev/null)
              if [ "$v" = "1" ]; then printf 'SleepDisabled\\t1\\n'; fi
              exit 0
            fi
            if [ "$1" = "-a" ] && [ "$2" = "disablesleep" ]; then
              echo "SET $3" >> '\(logURL.path)'
              if [ -e '\(failURL.path)' ]; then exit 1; fi
              printf '%s' "$3" > '\(stateURL.path)'
              exit 0
            fi
            exit 1
            """
        try script.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)
        return PMSetStub(
            scriptURL: scriptURL, logURL: logURL, stateURL: stateURL, failURL: failURL,
            unreadableURL: unreadableURL, failOnCallURL: failOnCallURL,
            forceZeroOnCallURL: forceZeroOnCallURL)
    }

    func log() throws -> [String] {
        guard FileManager.default.fileExists(atPath: logURL.path) else { return [] }
        let text = try String(contentsOf: logURL, encoding: .utf8)
        return text.split(separator: "\n").map(String.init)
    }
}

private func waitUntil(timeout: TimeInterval = 30, _ condition: () throws -> Bool) rethrows -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if try condition() { return true }
        Thread.sleep(forTimeInterval: 0.02)
    }
    return try condition()
}

private struct HarnessContext {
    let dir: URL
    let flagURL: URL
    let leaseURL: URL
    let heartbeatURL: URL
    let stub: PMSetStub
    let child: Process
    let harness: Process

    func heartbeatCount() throws -> Int {
        guard FileManager.default.fileExists(atPath: heartbeatURL.path) else { return 0 }
        let text = try String(contentsOf: heartbeatURL, encoding: .utf8)
        return text.split(separator: "\n").count
    }

    func cleanup() {
        if harness.isRunning { harness.terminate() }
        if child.isRunning { child.terminate() }
        try? FileManager.default.removeItem(at: dir)
    }
}

private func makeHarness(
    pollInterval: TimeInterval = 0.05,
    dir: URL? = nil,
    flagURL: URL? = nil,
    leaseURL: URL? = nil,
    environment: [String: String]? = nil
) throws -> HarnessContext {
    let dir = try dir ?? {
        let d = FileManager.default.temporaryDirectory
            .appendingPathComponent("letitbrew-watchdog-harness-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    let stub = try PMSetStub.make(in: dir)
    let flagURL = flagURL ?? dir.appendingPathComponent("flag")
    let leaseURL = leaseURL ?? dir.appendingPathComponent("lease")
    let heartbeatURL = dir.appendingPathComponent("heartbeat")

    let child = Process()
    child.executableURL = URL(fileURLWithPath: "/bin/sh")
    child.arguments = ["-c", "sleep 30"]
    try child.run()

    let command = OsascriptSleepWatchdog.watchdogCommand(
        flagPath: flagURL.path, appPID: child.processIdentifier, leasePath: leaseURL.path,
        pmsetPath: stub.scriptURL.path, pollInterval: pollInterval, heartbeatPath: heartbeatURL.path)

    let harness = Process()
    harness.executableURL = URL(fileURLWithPath: "/bin/sh")
    harness.arguments = ["-c", command + "\nwait"]
    if let environment { harness.environment = environment }
    try harness.run()

    return HarnessContext(
        dir: dir, flagURL: flagURL, leaseURL: leaseURL, heartbeatURL: heartbeatURL, stub: stub,
        child: child, harness: harness)
}

private func waitForExit(
    _ process: Process, timeout: TimeInterval = 30,
    sourceLocation: SourceLocation = #_sourceLocation
) {
    let completed = waitUntil(timeout: timeout) { !process.isRunning }
    if !completed {
        Issue.record(
            "watchdog harness did not exit within \(timeout)s", sourceLocation: sourceLocation)
    }
    if process.isRunning { process.terminate() }
}

private func expectNoActionAfterSeveralCycles(
    _ ctx: HarnessContext, minimumCycles: Int = 5, timeout: TimeInterval = 30
) throws {
    let baseline = try ctx.heartbeatCount()
    let advanced = try waitUntil(timeout: timeout) {
        try ctx.heartbeatCount() >= baseline + minimumCycles
    }
    #expect(advanced, "the loop never completed \(minimumCycles) cycles to observe")
    #expect(try ctx.stub.log().isEmpty)
}

@Test func harnessEngagesAndReleasesWhenSleepWasAlreadyEnabled() throws {
    let ctx = try makeHarness()
    defer { ctx.cleanup() }

    try Data().write(to: ctx.flagURL)
    #expect(try waitUntil { try ctx.stub.log().contains("SET 1") })

    try? FileManager.default.removeItem(at: ctx.flagURL)
    #expect(try waitUntil { try ctx.stub.log() == ["SET 1", "SET 0"] })
    #expect(try ctx.stub.log() == ["SET 1", "SET 0"])
    #expect(waitUntil { !FileManager.default.fileExists(atPath: ctx.leaseURL.path) })

    ctx.child.terminate()
    waitForExit(ctx.harness)
}

@Test func harnessRestoresToThePriorDisabledValueNotZero() throws {
    let ctx = try makeHarness()
    defer { ctx.cleanup() }

    try "1".write(to: ctx.stub.stateURL, atomically: true, encoding: .utf8)

    try Data().write(to: ctx.flagURL)
    #expect(try waitUntil { try ctx.stub.log().contains("SET 1") })

    let debt = try #require(
        SleepWatchdogDebt.load(from: ctx.leaseURL.appendingPathComponent("debt")))
    #expect(debt.priorValue == true)

    try? FileManager.default.removeItem(at: ctx.flagURL)
    #expect(try waitUntil { try ctx.stub.log() == ["SET 1", "SET 1"] })
    #expect(try ctx.stub.log() == ["SET 1", "SET 1"])

    ctx.child.terminate()
    waitForExit(ctx.harness)
}

@Test func harnessRestoresOnProcessDeathWithoutTheFlagEverBeingRemoved() throws {
    let ctx = try makeHarness()
    defer { ctx.cleanup() }

    try Data().write(to: ctx.flagURL)
    #expect(try waitUntil { try ctx.stub.log().contains("SET 1") })

    ctx.child.terminate()
    waitForExit(ctx.harness)

    #expect(try ctx.stub.log() == ["SET 1", "SET 0"])
    #expect(!FileManager.default.fileExists(atPath: ctx.leaseURL.path))
}

@Test func harnessNeverEngagesIfTheLeaseCannotBeCreated() throws {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("letitbrew-watchdog-harness-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let ctx = try makeHarness(
        dir: dir, leaseURL: dir.appendingPathComponent("no-such-subdir/lease"))
    defer { ctx.cleanup() }

    try Data().write(to: ctx.flagURL)
    try expectNoActionAfterSeveralCycles(ctx)

    ctx.child.terminate()
    waitForExit(ctx.harness)
}

@Test func harnessIgnoresAStaleFlagLeftAtADifferentPathByACrashedRun() throws {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("letitbrew-watchdog-harness-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    try Data().write(to: dir.appendingPathComponent("old-run-abc123.flag"))

    let ctx = try makeHarness(dir: dir, flagURL: dir.appendingPathComponent("this-run-xyz789.flag"))
    defer { ctx.cleanup() }

    try expectNoActionAfterSeveralCycles(ctx)

    ctx.child.terminate()
    waitForExit(ctx.harness)
}

@Test func harnessRefusesToEngageWhileAnotherLeaseAlreadyExists() throws {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("letitbrew-watchdog-harness-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let leaseURL = dir.appendingPathComponent("lease")
    try FileManager.default.createDirectory(at: leaseURL, withIntermediateDirectories: true)
    let staleDebtText =
        "app_pid=1\nwatchdog_pid=2\nwatchdog_start=Thu Jan  1 00:00:00 1970\nprior=0\nsetAt=1700000000\n"
    try staleDebtText.write(
        to: leaseURL.appendingPathComponent("debt"), atomically: true, encoding: .utf8)

    let ctx = try makeHarness(dir: dir, leaseURL: leaseURL)
    defer { ctx.cleanup() }

    try "1".write(to: ctx.stub.stateURL, atomically: true, encoding: .utf8)
    try Data().write(to: ctx.flagURL)
    try expectNoActionAfterSeveralCycles(ctx)

    let debt = try #require(
        SleepWatchdogDebt.load(from: leaseURL.appendingPathComponent("debt")))
    #expect(debt.priorValue == false)
    #expect(debt.watchdogPID == 2)

    ctx.child.terminate()
    waitForExit(ctx.harness)
}

@Test func harnessRefusesToEngageWhenTheInitialReadIsUnreadable() throws {
    let ctx = try makeHarness()
    defer { ctx.cleanup() }

    try Data().write(to: ctx.stub.unreadableURL)
    try Data().write(to: ctx.flagURL)
    try expectNoActionAfterSeveralCycles(ctx)
    #expect(!FileManager.default.fileExists(atPath: ctx.leaseURL.path))

    ctx.child.terminate()
    waitForExit(ctx.harness)
}

@Test func harnessKeepsTheDebtWhenTheReleaseReadBackIsUnreadable() throws {
    let ctx = try makeHarness()
    defer { ctx.cleanup() }

    try Data().write(to: ctx.flagURL)
    #expect(try waitUntil { try ctx.stub.log().contains("SET 1") })

    try Data().write(to: ctx.stub.unreadableURL)
    try? FileManager.default.removeItem(at: ctx.flagURL)

    let baseline = try ctx.heartbeatCount()
    #expect(try waitUntil { try ctx.heartbeatCount() >= baseline + 5 })
    #expect(FileManager.default.fileExists(atPath: ctx.leaseURL.path))
    let debtDuringOutage = try #require(
        SleepWatchdogDebt.load(from: ctx.leaseURL.appendingPathComponent("debt")))
    #expect(debtDuringOutage.priorValue == false)
    let logDuringOutage = try ctx.stub.log()
    try #require(logDuringOutage.count > 1)
    #expect(logDuringOutage[0] == "SET 1")
    #expect(logDuringOutage.dropFirst().allSatisfy { $0 == "SET 0" })

    try? FileManager.default.removeItem(at: ctx.stub.unreadableURL)
    #expect(waitUntil { !FileManager.default.fileExists(atPath: ctx.leaseURL.path) })
    let finalLog = try ctx.stub.log()
    try #require(finalLog.count > 1)
    #expect(finalLog[0] == "SET 1")
    #expect(finalLog.dropFirst().allSatisfy { $0 == "SET 0" })

    ctx.child.terminate()
    waitForExit(ctx.harness)
}

@Test func harnessCommitsAnEngageEvenWhenItsOwnConfirmReadIsUnreadable() throws {
    let ctx = try makeHarness()
    defer { ctx.cleanup() }

    try "2".write(to: ctx.stub.failOnCallURL, atomically: true, encoding: .utf8)

    try Data().write(to: ctx.flagURL)
    #expect(try waitUntil { try ctx.stub.log().contains("SET 1") })

    let debt = try #require(
        SleepWatchdogDebt.load(from: ctx.leaseURL.appendingPathComponent("debt")))
    #expect(debt.priorValue == false)

    try? FileManager.default.removeItem(at: ctx.flagURL)
    #expect(waitUntil { !FileManager.default.fileExists(atPath: ctx.leaseURL.path) })
    #expect(try ctx.stub.log() == ["SET 1", "SET 0"])

    ctx.child.terminate()
    waitForExit(ctx.harness)
}

@Test func harnessKeepsTheLeaseWhenEngageConfirmReadsBackZeroWithPriorOne() throws {
    let ctx = try makeHarness()
    defer { ctx.cleanup() }

    try "1".write(to: ctx.stub.stateURL, atomically: true, encoding: .utf8)
    try "2".write(to: ctx.stub.forceZeroOnCallURL, atomically: true, encoding: .utf8)

    try Data().write(to: ctx.flagURL)
    #expect(try waitUntil { try ctx.stub.log().contains("SET 1") })

    #expect(FileManager.default.fileExists(atPath: ctx.leaseURL.path))
    let debt = try #require(
        SleepWatchdogDebt.load(from: ctx.leaseURL.appendingPathComponent("debt")))
    #expect(debt.priorValue == true)

    try? FileManager.default.removeItem(at: ctx.flagURL)
    #expect(waitUntil { !FileManager.default.fileExists(atPath: ctx.leaseURL.path) })
    #expect(try ctx.stub.log() == ["SET 1", "SET 1"])

    ctx.child.terminate()
    waitForExit(ctx.harness)
}

@Test func debtStatusReportsOrphanedWhenTheWatchdogLoopDiesButTheAppStaysAlive() throws {
    let ctx = try makeHarness()
    defer { ctx.cleanup() }

    try Data().write(to: ctx.flagURL)
    #expect(try waitUntil { try ctx.stub.log().contains("SET 1") })

    let debt = try #require(
        SleepWatchdogDebt.load(from: ctx.leaseURL.appendingPathComponent("debt")))
    #expect(kill(ctx.child.processIdentifier, 0) == 0)

    #expect(waitUntil { SleepWatchdogDebtCheck.status(at: ctx.leaseURL) == .held(debt) })

    #expect(kill(debt.watchdogPID, SIGKILL) == 0)
    #expect(waitUntil { kill(debt.watchdogPID, 0) != 0 })
    #expect(kill(ctx.child.processIdentifier, 0) == 0)

    let status = SleepWatchdogDebtCheck.status(at: ctx.leaseURL)
    guard case .orphaned(let orphanedDebt) = status else {
        Issue.record("expected .orphaned (app alive, watchdog dead), got \(status)")
        return
    }
    #expect(orphanedDebt.watchdogPID == debt.watchdogPID)

    ctx.child.terminate()
}

private let readableDeadWatchdogPriorZero =
    "app_pid=1\nwatchdog_pid=999999\nwatchdog_start=Thu Jan  1 00:00:00 1970\nprior=0\nsetAt=1700000000\n"
private let readableDeadWatchdogPriorOne =
    "app_pid=1\nwatchdog_pid=999999\nwatchdog_start=Thu Jan  1 00:00:00 1970\nprior=1\nsetAt=1700000000\n"

private func makeRepairFixture() throws -> (dir: URL, stub: PMSetStub, leaseURL: URL) {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("letitbrew-repair-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let stub = try PMSetStub.make(in: dir)
    let leaseURL = dir.appendingPathComponent("lease")
    try FileManager.default.createDirectory(at: leaseURL, withIntermediateDirectories: true)
    return (dir, stub, leaseURL)
}

private func runRepairCommand(leasePath: String, pmsetPath: String) throws -> Process {
    let command = OsascriptSleepWatchdog.repairCommand(leasePath: leasePath, pmsetPath: pmsetPath)
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    process.arguments = ["-c", command]
    try process.run()
    process.waitUntilExit()
    return process
}

@Test func repairCommandNeverGrepsForANumericPidAsALivenessCheck() {
    let command = OsascriptSleepWatchdog.repairCommand(leasePath: "/tmp/lease")
    #expect(!command.contains("grep"))
    #expect(command.contains("kill -0"))
}

@Test func caseARefusesAndDeletesNothingWhenTheLiveValueIsUnreadable() throws {
    let (dir, stub, leaseURL) = try makeRepairFixture()
    defer { try? FileManager.default.removeItem(at: dir) }
    try Data().write(to: stub.unreadableURL)
    try readableDeadWatchdogPriorZero.write(
        to: leaseURL.appendingPathComponent("debt"), atomically: true, encoding: .utf8)

    let process = try runRepairCommand(leasePath: leaseURL.path, pmsetPath: stub.scriptURL.path)

    #expect(process.terminationStatus != 0)
    #expect(FileManager.default.fileExists(atPath: leaseURL.path))
    #expect(try stub.log().isEmpty)
}

@Test func caseBDeletesTheLeaseWhenLiveAlreadyMatchesTheRecordedPriorAndTheWatchdogIsDead() throws {
    let (dir, stub, leaseURL) = try makeRepairFixture()
    defer { try? FileManager.default.removeItem(at: dir) }
    try readableDeadWatchdogPriorZero.write(
        to: leaseURL.appendingPathComponent("debt"), atomically: true, encoding: .utf8)

    let process = try runRepairCommand(leasePath: leaseURL.path, pmsetPath: stub.scriptURL.path)

    #expect(process.terminationStatus == 0)
    #expect(!FileManager.default.fileExists(atPath: leaseURL.path))
    #expect(try stub.log().isEmpty)
}

@Test func caseBRestoresToTheRecordedPriorThenDeletesWhenLiveDiffersAndTheWatchdogIsDead() throws {
    let (dir, stub, leaseURL) = try makeRepairFixture()
    defer { try? FileManager.default.removeItem(at: dir) }
    try "1".write(to: stub.stateURL, atomically: true, encoding: .utf8)
    try readableDeadWatchdogPriorZero.write(
        to: leaseURL.appendingPathComponent("debt"), atomically: true, encoding: .utf8)

    let process = try runRepairCommand(leasePath: leaseURL.path, pmsetPath: stub.scriptURL.path)

    #expect(process.terminationStatus == 0)
    #expect(try stub.log() == ["SET 0"])
    #expect(!FileManager.default.fileExists(atPath: leaseURL.path))
}

@Test func caseBKeepsTheLeaseWhenTheRestoreWriteDoesNotTakeEffect() throws {
    let (dir, stub, leaseURL) = try makeRepairFixture()
    defer { try? FileManager.default.removeItem(at: dir) }
    try Data().write(to: stub.failURL)
    try readableDeadWatchdogPriorOne.write(
        to: leaseURL.appendingPathComponent("debt"), atomically: true, encoding: .utf8)

    let process = try runRepairCommand(leasePath: leaseURL.path, pmsetPath: stub.scriptURL.path)

    #expect(process.terminationStatus != 0)
    #expect(try stub.log() == ["SET 1"])
    #expect(FileManager.default.fileExists(atPath: leaseURL.path))
    #expect(SleepWatchdogDebt.load(from: leaseURL.appendingPathComponent("debt")) != nil)
}

@Test func caseBRefusesWhenALiveWatchdogActuallyOwnsTheLease() throws {
    let child = Process()
    child.executableURL = URL(fileURLWithPath: "/bin/sh")
    child.arguments = ["-c", "sleep 30"]
    try child.run()
    defer {
        if child.isRunning { child.terminate() }
    }
    let start = try #require(
        SleepWatchdogDebtCheck.currentProcessStartTime(pid: child.processIdentifier))

    let (dir, stub, leaseURL) = try makeRepairFixture()
    defer { try? FileManager.default.removeItem(at: dir) }
    let liveDebtText = "app_pid=1\nwatchdog_pid=\(child.processIdentifier)\n"
        + "watchdog_start=\(start)\nprior=0\nsetAt=1700000000\n"
    try liveDebtText.write(
        to: leaseURL.appendingPathComponent("debt"), atomically: true, encoding: .utf8)

    let process = try runRepairCommand(leasePath: leaseURL.path, pmsetPath: stub.scriptURL.path)

    #expect(process.terminationStatus != 0)
    #expect(FileManager.default.fileExists(atPath: leaseURL.path))
    #expect(try stub.log().isEmpty)
}

@Test func caseCDeletesTheLeaseWhenTheDebtIsUnreadableAndLiveIsZero() throws {
    let (dir, stub, leaseURL) = try makeRepairFixture()
    defer { try? FileManager.default.removeItem(at: dir) }

    let process = try runRepairCommand(leasePath: leaseURL.path, pmsetPath: stub.scriptURL.path)

    #expect(process.terminationStatus == 0)
    #expect(!FileManager.default.fileExists(atPath: leaseURL.path))
    #expect(try stub.log().isEmpty)
}

@Test func caseCRefusesAndNamesTheManualCommandWhenTheDebtIsUnreadableAndLiveIsOne() throws {
    let (dir, stub, leaseURL) = try makeRepairFixture()
    defer { try? FileManager.default.removeItem(at: dir) }
    try "1".write(to: stub.stateURL, atomically: true, encoding: .utf8)
    try "garbage, not key=value at all".write(
        to: leaseURL.appendingPathComponent("debt"), atomically: true, encoding: .utf8)

    let command = OsascriptSleepWatchdog.repairCommand(
        leasePath: leaseURL.path, pmsetPath: stub.scriptURL.path)
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    process.arguments = ["-c", command]
    let errorPipe = Pipe()
    process.standardError = errorPipe
    try process.run()
    let stderrData = errorPipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()

    #expect(process.terminationStatus != 0)
    #expect(FileManager.default.fileExists(atPath: leaseURL.path))
    #expect(try stub.log().isEmpty)
    let stderr = String(decoding: stderrData, as: UTF8.self)
    #expect(stderr.contains("sudo pmset -a disablesleep 0"))
}

@Test func regressionReadableDebtWithPriorZeroDoesNotDeleteWhenLiveHasBecomeOneAndTheRestoreFails() throws {
    let (dir, stub, leaseURL) = try makeRepairFixture()
    defer { try? FileManager.default.removeItem(at: dir) }
    try "1".write(to: stub.stateURL, atomically: true, encoding: .utf8)
    try Data().write(to: stub.failURL)
    try readableDeadWatchdogPriorZero.write(
        to: leaseURL.appendingPathComponent("debt"), atomically: true, encoding: .utf8)

    let process = try runRepairCommand(leasePath: leaseURL.path, pmsetPath: stub.scriptURL.path)

    #expect(process.terminationStatus != 0)
    #expect(try stub.log() == ["SET 0"])
    #expect(FileManager.default.fileExists(atPath: leaseURL.path))
    let debt = try #require(
        SleepWatchdogDebt.load(from: leaseURL.appendingPathComponent("debt")))
    #expect(debt.priorValue == false)
}

private final class RepairActionSpy {
    var deleteCallCount = 0
    var deleteResult = true
    var escalateCallCount = 0
    var escalateResult: SleepSettingResult = .applied

    func unprivilegedDelete() -> Bool {
        deleteCallCount += 1
        return deleteResult
    }

    func escalate() -> SleepSettingResult {
        escalateCallCount += 1
        return escalateResult
    }
}

private let repairSpyDebtPriorZero = SleepWatchdogDebt(
    appPID: 1, watchdogPID: 999_999, watchdogStartedAt: "Thu Jan  1 00:00:00 1970",
    priorValue: false, setAt: Date(timeIntervalSince1970: 1_700_000_000))

@Test func repairShortcutDeletesWithoutEscalatingWhenLiveMatchesRecordedPriorAndWatchdogIsDead() {
    let spy = RepairActionSpy()
    let outcome = SleepWatchdogRepair.run(
        status: .orphaned(repairSpyDebtPriorZero), live: false,
        unprivilegedDelete: spy.unprivilegedDelete, escalate: spy.escalate)

    #expect(outcome == .clearedWithoutPrivilege)
    #expect(spy.deleteCallCount == 1)
    #expect(spy.escalateCallCount == 0)
}

@Test func repairShortcutRefusesToDeleteAndEscalatesWhenLiveDiffersFromRecordedPrior() {
    let spy = RepairActionSpy()
    let outcome = SleepWatchdogRepair.run(
        status: .orphaned(repairSpyDebtPriorZero), live: true,
        unprivilegedDelete: spy.unprivilegedDelete, escalate: spy.escalate)

    #expect(outcome == .escalated(.applied))
    #expect(spy.deleteCallCount == 0)
    #expect(spy.escalateCallCount == 1)
}

@Test func repairEscalatesWhenTheUnprivilegedDeleteFailsOnARootOwnedLease() {
    let spy = RepairActionSpy()
    spy.deleteResult = false
    let outcome = SleepWatchdogRepair.run(
        status: .orphaned(repairSpyDebtPriorZero), live: false,
        unprivilegedDelete: spy.unprivilegedDelete, escalate: spy.escalate)

    #expect(outcome == .escalated(.applied))
    #expect(spy.deleteCallCount == 1)
    #expect(spy.escalateCallCount == 1)
}

@Test func repairRefusesWithNoPromptWhenALiveWatchdogOwnsTheLease() {
    let spy = RepairActionSpy()
    let outcome = SleepWatchdogRepair.run(
        status: .held(repairSpyDebtPriorZero), live: false,
        unprivilegedDelete: spy.unprivilegedDelete, escalate: spy.escalate)

    guard case .refused = outcome else {
        Issue.record("expected .refused, got \(outcome)")
        return
    }
    #expect(spy.deleteCallCount == 0)
    #expect(spy.escalateCallCount == 0)
}

@Test func repairRefusesWithNoPromptWhenLiveIsUnreadableForAnOrphanedDebt() {
    let spy = RepairActionSpy()
    let outcome = SleepWatchdogRepair.run(
        status: .orphaned(repairSpyDebtPriorZero), live: nil,
        unprivilegedDelete: spy.unprivilegedDelete, escalate: spy.escalate)

    guard case .refused = outcome else {
        Issue.record("expected .refused, got \(outcome)")
        return
    }
    #expect(spy.deleteCallCount == 0)
    #expect(spy.escalateCallCount == 0)
}

@Test func repairRefusesWithNoPromptWhenTheDebtIsUnreadableAndLiveIsAlsoUnreadable() {
    let spy = RepairActionSpy()
    let outcome = SleepWatchdogRepair.run(
        status: .unreadable, live: nil,
        unprivilegedDelete: spy.unprivilegedDelete, escalate: spy.escalate)

    guard case .refused = outcome else {
        Issue.record("expected .refused, got \(outcome)")
        return
    }
    #expect(spy.deleteCallCount == 0)
    #expect(spy.escalateCallCount == 0)
}

@Test func repairRefusesWithNoPromptWhenTheDebtIsUnreadableAndLiveIsOne() {
    let spy = RepairActionSpy()
    let outcome = SleepWatchdogRepair.run(
        status: .unreadable, live: true,
        unprivilegedDelete: spy.unprivilegedDelete, escalate: spy.escalate)

    guard case .refused(let message) = outcome else {
        Issue.record("expected .refused, got \(outcome)")
        return
    }
    #expect(message.contains("sudo pmset -a disablesleep 0"))
    #expect(spy.deleteCallCount == 0)
    #expect(spy.escalateCallCount == 0)
}

@Test func repairUnreadableDebtWithLiveZeroDeletesWithoutEscalating() {
    let spy = RepairActionSpy()
    let outcome = SleepWatchdogRepair.run(
        status: .unreadable, live: false,
        unprivilegedDelete: spy.unprivilegedDelete, escalate: spy.escalate)

    #expect(outcome == .clearedWithoutPrivilege)
    #expect(spy.deleteCallCount == 1)
    #expect(spy.escalateCallCount == 0)
}

@Test func repairReportsNothingToDoWhenNoLeaseExists() {
    let spy = RepairActionSpy()
    let outcome = SleepWatchdogRepair.run(
        status: .none, live: false,
        unprivilegedDelete: spy.unprivilegedDelete, escalate: spy.escalate)

    #expect(outcome == .nothingToRepair)
    #expect(spy.deleteCallCount == 0)
    #expect(spy.escalateCallCount == 0)
}

@Test func watchdogFilesLiveInTheSnoozyApplicationSupportFolder() {
    #expect(OsascriptSleepWatchdog.defaultLeaseURL.deletingLastPathComponent() == SessionStorage.applicationSupportDirectory)
    #expect(OsascriptSleepWatchdog.defaultFlagURL.deletingLastPathComponent() == SessionStorage.applicationSupportDirectory)
}
