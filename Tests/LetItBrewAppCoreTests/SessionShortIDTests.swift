import Foundation
import Testing
@testable import LetItBrewAppCore
import LetItBrewCore

private func record(_ parent: String, child: String? = nil, agent: AgentID = .codex) -> String {
    HookRecordID(agent: agent, parentID: parent, childID: child)!.encoded
}

@Test func shortIDsAreTheLastFourCharactersOfTheAgentsOwnSessionID() {
    let codex = record("0199a3f2-5279-7c11-9876-d1e2f3a47f3a")
    let child = record("0199a3f2-5279-7c11-9876-d1e2f3a47f3a", child: "agent-c5-b0")
    let ids = MenuRepositoryPresentationPolicy.uniqueShortIDs(for: [codex, child, "7d20", "preview-one_2db1"])

    #expect(ids == [codex: "7f3a", child: "c5b0", "7d20": "7d20", "preview-one_2db1": "2db1"])
}

@Test func sessionsWithTheSameEndingGetDifferentShortIDs() {
    let first = "a-7f3a"
    let second = "b-7F3A"
    let ids = MenuRepositoryPresentationPolicy.uniqueShortIDs(for: [second, first])

    #expect(ids[first] == "7f3a")
    #expect(ids[second] == "e511")
    #expect(MenuRepositoryPresentationPolicy.uniqueShortIDs(for: [first, second]) == ids)
}

@Test func sessionIDsTooShortToCutUseTheirHashAndStepPastOnesInUse() {
    #expect(MenuRepositoryPresentationPolicy.uniqueShortIDs(for: ["ab"]) == ["ab": "fb8e"])
    #expect(MenuRepositoryPresentationPolicy.uniqueShortIDs(for: ["ab", "session-FB8E"])
        == ["ab": "fb8f", "session-FB8E": "FB8E"])
}
