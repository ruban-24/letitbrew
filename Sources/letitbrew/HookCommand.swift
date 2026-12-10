import Foundation
import LetItBrewCore

func runHook(
    agent: AgentID,
    event: String,
    storage: SessionStorage = SessionStorage()
) -> Int32 {
    let input = FileHandle.standardInput.readDataToEndOfFile()
    let payload = (try? JSONDecoder().decode(HookPayload.self, from: input)) ?? HookPayload()

    try? HookSessionUpdater.apply(
        event: event,
        payload: payload,
        agent: agent,
        agentPID: ProcessAncestry.hookAgentPID(),
        observedAt: Date(),
        storage: storage
    )
    return 0
}
