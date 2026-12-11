import Foundation
import Testing
@testable import LetItBrewAppCore

private final class FakeMoveOperations: MoveToApplicationsOperations, @unchecked Sendable {
    enum Call: Equatable {
        case copy(from: String, to: String)
        case trash(String)
        case move(from: String, to: String)
        case remove(String)
        case open(String)
        case detachAfterQuit(String)
    }

    private let lock = NSLock()
    private var log: [Call] = []
    var existing: Set<String> = []
    var running: Set<String> = []
    var failingCopy = false
    var failingOpen = false
    var failingDetach = false
    var failingMoveTo: String?

    var calls: [Call] {
        lock.lock()
        defer { lock.unlock() }
        return log
    }

    private func record(_ call: Call) {
        lock.lock()
        log.append(call)
        lock.unlock()
    }

    func itemExists(at url: URL) -> Bool { existing.contains(url.path) }

    func appIsRunning(at url: URL) -> Bool { running.contains(url.path) }

    func copyApp(from source: URL, to destination: URL) throws {
        record(.copy(from: source.path, to: destination.path))
        if failingCopy { throw FakeFailure() }
    }

    func trashItem(at url: URL) throws { record(.trash(url.path)) }

    func moveItem(from source: URL, to destination: URL) throws {
        record(.move(from: source.path, to: destination.path))
        if destination.path == failingMoveTo { throw FakeFailure() }
    }

    func removeItem(at url: URL) { record(.remove(url.path)) }

    func openApp(at url: URL) async throws {
        record(.open(url.path))
        if failingOpen { throw FakeFailure() }
    }

    func detachVolumeWhenThisCopyQuits(_ volume: URL) throws {
        record(.detachAfterQuit(volume.path))
        if failingDetach { throw FakeFailure() }
    }
}

private struct FakeFailure: Error {}

private final class StageLog: @unchecked Sendable {
    private let lock = NSLock()
    private var stages: [MoveToApplicationsStage] = []

    func append(_ stage: MoveToApplicationsStage) {
        lock.lock()
        stages.append(stage)
        lock.unlock()
    }

    var all: [MoveToApplicationsStage] {
        lock.lock()
        defer { lock.unlock() }
        return stages
    }
}

@Suite struct MoveToApplicationsTests {
    private let plan = MoveToApplicationsPlan.make(
        app: URL(fileURLWithPath: "/Volumes/Snoozy 1/Snoozy.app"),
        diskImageMountPoints: [URL(fileURLWithPath: "/Volumes/Snoozy 1")]
    )

    @Test func aFreshMoveCopiesOpensTheNewCopyAndOnlyThenHandsOffTheEject() async throws {
        let operations = FakeMoveOperations()
        let stages = StageLog()

        let outcome = try await MoveToApplications.run(
            plan,
            replacingExisting: false,
            operations: operations
        ) { stages.append($0) }

        #expect(outcome == .opened)
        #expect(stages.all == [.copying, .opening])
        #expect(operations.calls == [
            .remove("/Applications/.Snoozy.app.moving"),
            .copy(from: "/Volumes/Snoozy 1/Snoozy.app", to: "/Applications/.Snoozy.app.moving"),
            .move(from: "/Applications/.Snoozy.app.moving", to: "/Applications/Snoozy.app"),
            .open("/Applications/Snoozy.app"),
            .detachAfterQuit("/Volumes/Snoozy 1"),
        ])
    }

    @Test func anExistingCopyAsksToReplaceAndTouchesNothing() async throws {
        let operations = FakeMoveOperations()
        operations.existing = ["/Applications/Snoozy.app"]

        let outcome = try await MoveToApplications.run(
            plan, replacingExisting: false, operations: operations
        ) { _ in }

        #expect(outcome == .askToReplace)
        #expect(operations.calls.isEmpty)
    }

    @Test func replacingACopyThatIsStillRunningAsksToQuitItAndTouchesNothing() async throws {
        let operations = FakeMoveOperations()
        operations.existing = ["/Applications/Snoozy.app"]
        operations.running = ["/Applications/Snoozy.app"]

        let outcome = try await MoveToApplications.run(
            plan, replacingExisting: true, operations: operations
        ) { _ in }

        #expect(outcome == .quitOtherCopyFirst)
        #expect(operations.calls.isEmpty)
    }

    @Test func replacingSetsTheOldCopyAsideOnlyAfterTheNewOneIsCopiedThenTrashesIt() async throws {
        let operations = FakeMoveOperations()
        operations.existing = ["/Applications/Snoozy.app"]

        let outcome = try await MoveToApplications.run(
            plan, replacingExisting: true, operations: operations
        ) { _ in }

        #expect(outcome == .opened)
        let calls = operations.calls
        guard calls.count == 7, case let .move("/Applications/Snoozy.app", backup) = calls[2] else {
            Issue.record("unexpected calls \(calls)")
            return
        }
        #expect(URL(fileURLWithPath: backup).deletingLastPathComponent().path == "/Applications")
        #expect(!backup.hasSuffix(".app"))
        #expect(calls == [
            .remove("/Applications/.Snoozy.app.moving"),
            .copy(from: "/Volumes/Snoozy 1/Snoozy.app", to: "/Applications/.Snoozy.app.moving"),
            .move(from: "/Applications/Snoozy.app", to: backup),
            .move(from: "/Applications/.Snoozy.app.moving", to: "/Applications/Snoozy.app"),
            .trash(backup),
            .open("/Applications/Snoozy.app"),
            .detachAfterQuit("/Volumes/Snoozy 1"),
        ])
    }

    @Test func aFailedSwapPutsTheOldCopyBackSoApplicationsIsNeverLeftEmpty() async throws {
        let operations = FakeMoveOperations()
        operations.existing = ["/Applications/Snoozy.app"]
        operations.failingMoveTo = "/Applications/Snoozy.app"

        await #expect(throws: MoveToApplicationsFailure(stage: .copying)) {
            try await MoveToApplications.run(
                plan, replacingExisting: true, operations: operations
            ) { _ in }
        }
        let calls = operations.calls
        guard calls.count >= 3, case let .move("/Applications/Snoozy.app", backup) = calls[2] else {
            Issue.record("unexpected calls \(calls)")
            return
        }
        #expect(Array(calls.dropFirst(3)) == [
            .move(from: "/Applications/.Snoozy.app.moving", to: "/Applications/Snoozy.app"),
            .move(from: backup, to: "/Applications/Snoozy.app"),
            .remove("/Applications/.Snoozy.app.moving"),
        ])
    }

    @Test func aFailedCopyRemovesTheStagedCopyKeepsTheOldOneAndOpensNothing() async throws {
        let operations = FakeMoveOperations()
        operations.existing = ["/Applications/Snoozy.app"]
        operations.failingCopy = true

        await #expect(throws: MoveToApplicationsFailure(stage: .copying)) {
            try await MoveToApplications.run(
                plan, replacingExisting: true, operations: operations
            ) { _ in }
        }
        #expect(operations.calls == [
            .remove("/Applications/.Snoozy.app.moving"),
            .copy(from: "/Volumes/Snoozy 1/Snoozy.app", to: "/Applications/.Snoozy.app.moving"),
            .remove("/Applications/.Snoozy.app.moving"),
        ])
    }

    @Test func aCopyThatDoesNotOpenNeverEjectsTheDiskImage() async throws {
        let operations = FakeMoveOperations()
        operations.failingOpen = true

        await #expect(throws: MoveToApplicationsFailure(stage: .opening)) {
            try await MoveToApplications.run(
                plan, replacingExisting: false, operations: operations
            ) { _ in }
        }
        #expect(!operations.calls.contains(.detachAfterQuit("/Volumes/Snoozy 1")))
    }

    @Test func aFailedEjectHandOffStillLetsThisCopyQuit() async throws {
        let operations = FakeMoveOperations()
        operations.failingDetach = true

        let outcome = try await MoveToApplications.run(
            plan, replacingExisting: false, operations: operations
        ) { _ in }

        #expect(outcome == .opened)
    }

    @Test func aCopyOffADiskImageIsNeverMovedByThisFlow() async throws {
        let operations = FakeMoveOperations()
        let manual = MoveToApplicationsPlan.make(
            app: URL(fileURLWithPath: "/Users/test/Downloads/Snoozy.app"),
            diskImageMountPoints: []
        )

        await #expect(throws: MoveToApplicationsFailure(stage: .copying)) {
            try await MoveToApplications.run(
                manual, replacingExisting: true, operations: operations
            ) { _ in }
        }
        #expect(operations.calls.isEmpty)
    }

    @Test func retryingAfterAFailedOpenOpensTheCopyAgainWithoutCopyingIt() async throws {
        let operations = FakeMoveOperations()
        operations.existing = ["/Applications/Snoozy.app"]

        let outcome = try await MoveToApplications.reopen(plan, operations: operations)

        #expect(outcome == .opened)
        #expect(operations.calls == [
            .open("/Applications/Snoozy.app"),
            .detachAfterQuit("/Volumes/Snoozy 1"),
        ])
    }
}
