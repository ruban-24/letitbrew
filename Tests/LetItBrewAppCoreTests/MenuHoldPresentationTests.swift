import Foundation
import Testing
import LetItBrewAppCore
import LetItBrewCore

private let now = Date(timeIntervalSince1970: 10_000)

private func holdRows(_ labels: [String]) -> [MenuHoldPresentation] {
    MenuHoldPresentationPolicy.rows(
        from: labels.enumerated().map {
            HoldRecord(pid: Int32(100 + $0.offset), label: $0.element,
                       startedAt: now.addingTimeInterval(-125))
        },
        now: now
    )
}

private func agentRows(_ states: [MenuSessionState]) -> [MenuSessionPresentation] {
    MenuSessionPresentationPolicy.rows(
        from: states.enumerated().map {
            SessionMenuInput(id: "s\($0.offset)", tool: "claude", project: "app",
                             repositoryPath: "/work/app", state: $0.element,
                             activeWorkingTime: 60, updatedAt: now)
        },
        now: now
    )
}

@Test func holdRowReadsHoldingLabelWithElapsedTime() {
    let row = holdRows(["npm run build"]).first
    #expect(row?.title == "Holding · npm run build")
    #expect(row?.subtitle == "Command")
    #expect(row?.elapsedText == "2m")
}

@Test func pidAndBareHoldRowsNameWhatTheyHoldFor() {
    let rows = MenuHoldPresentationPolicy.rows(
        from: [
            HoldRecord(pid: 900, label: HoldRecord.processLabel(pid: 4_182), startedAt: now),
            HoldRecord(pid: 901, label: HoldRecord.terminalLabel, startedAt: now),
        ],
        now: now
    )
    #expect(rows.map(\.title) == ["Holding · Process 4182", "Holding · Terminal"])
    #expect(rows.map(\.subtitle) == ["Command", "Command"])
}

@Test func headerDetailCountsHolds() {
    #expect(MenuHeaderDetailCopy.resolve(context: .awake, rows: [], holdCount: 1)
        == "1 command is holding")
    #expect(MenuHeaderDetailCopy.resolve(context: .awake, rows: [], holdCount: 2)
        == "2 commands are holding")
    #expect(MenuHeaderDetailCopy.resolve(context: .awake, rows: agentRows([.working]), holdCount: 2)
        == "1 agent is working · 2 commands are holding")
    #expect(MenuHeaderDetailCopy.resolve(
        context: .awake, rows: agentRows([.working, .waitingForAnswer]), holdCount: 1
    ) == "1 agent is working · 1 command is holding · 1 waiting")
    #expect(MenuHeaderDetailCopy.resolve(context: .awake, rows: [], holdCount: 0)
        == "No agents are working")
}
