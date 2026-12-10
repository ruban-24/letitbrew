import Foundation

public enum HookSessionUpdater {
    public static func apply(
        event: String,
        payload: HookPayload,
        agent: AgentID,
        agentPID: Int32?,
        observedAt: Date,
        storage: SessionStorage
    ) throws {
        guard let sessionID = payload.recordID(agent: agent, event: event) else { return }
        guard let effect = HookReducer.reduce(
            agent: agent,
            event: event,
            toolName: payload.toolName,
            notificationType: payload.notificationType,
            source: payload.source,
            trigger: payload.trigger,
            backgroundWork: payload.backgroundWork,
            hasSessionCrons: payload.hasSessionCrons,
            errorRecoverable: payload.errorRecoverable,
            isInterrupt: payload.isInterrupt
        ) else { return }

        if agent.tracksSubagentFamilies,
           let identity = HookRecordID(encoded: sessionID),
           let parent = HookRecordID(agent: agent, parentID: identity.parentID) {
            try storage.withHookFamilyLock(parentID: parent.encoded) {
                let endedAt = try storage.terminalObservation(id: parent.encoded)
                if identity.childID != nil {
                    guard endedAt == nil else { return }
                    if let cutoff = storage.load(id: parent.encoded)?.childCutoff,
                       observedAt.timeIntervalSince1970 < cutoff { return }
                } else if endedAt != nil,
                          !["SessionStart", "UserPromptSubmit", "SessionEnd"].contains(event) {
                    return
                }

                func familyChildren() -> [SessionRecord] {
                    storage.loadAll().filter { record in
                        guard let child = HookRecordID(encoded: record.id) else { return false }
                        return child.agent == agent && child.parentID == identity.parentID
                            && child.childID != nil
                    }
                }

                let children: [SessionRecord]
                var staleChildCutoff: TimeInterval?
                var prunesUnlistedChildren = false
                if event == "SessionEnd", identity.childID == nil {
                    children = familyChildren()
                    guard !children.contains(where: {
                        ($0.eventObservedAt ?? $0.updatedAt.timeIntervalSince1970)
                            > observedAt.timeIntervalSince1970
                    }) else { return }
                } else if agent == .codex, ["Stop", "Interrupt"].contains(event),
                          identity.childID == nil,
                          let turn = storage.load(id: parent.encoded), turn.state.isInTurn,
                          let turnStartedAt = turn.promptObservedAt
                              ?? turn.stateChangedAt?.timeIntervalSince1970 {
                    staleChildCutoff = turnStartedAt
                    children = familyChildren().filter {
                        ($0.eventObservedAt ?? $0.updatedAt.timeIntervalSince1970) < turnStartedAt
                    }
                } else if agent == .claude, event == "Stop", identity.childID == nil,
                          let listed = payload.runningBackgroundTaskIDs {
                    prunesUnlistedChildren = true
                    children = familyChildren().filter { child in
                        guard let childID = HookRecordID(encoded: child.id)?.childID
                        else { return false }
                        return !listed.contains(childID)
                    }
                } else {
                    children = []
                }

                try applyRecord(
                    id: sessionID, effect: effect, event: event, payload: payload,
                    agent: agent, agentPID: agentPID, observedAt: observedAt, storage: storage,
                    reopenedAt: endedAt != nil && identity.childID == nil
                        ? observedAt.timeIntervalSince1970 : nil,
                    staleChildCutoff: staleChildCutoff
                )

                if event == "SessionEnd", identity.childID == nil,
                   try storage.terminalObservation(id: parent.encoded) == observedAt.timeIntervalSince1970 {
                    for record in children {
                        try storage.mutate(id: record.id, observedAt: observedAt.timeIntervalSince1970) { _ in
                            .delete
                        }
                    }
                } else if let staleChildCutoff,
                          storage.load(id: parent.encoded)?.eventObservedAt
                              == observedAt.timeIntervalSince1970 {
                    for record in children {
                        try storage.mutate(id: record.id, observedAt: staleChildCutoff) { previous in
                            guard let previous,
                                  (previous.eventObservedAt ?? previous.updatedAt.timeIntervalSince1970)
                                      < staleChildCutoff
                            else { return .keep }
                            return .delete
                        }
                    }
                } else if prunesUnlistedChildren,
                          storage.load(id: parent.encoded)?.eventObservedAt
                              == observedAt.timeIntervalSince1970 {
                    for record in children {
                        try storage.mutate(id: record.id, observedAt: observedAt.timeIntervalSince1970) { previous in
                            guard let previous,
                                  (previous.eventObservedAt ?? previous.updatedAt.timeIntervalSince1970)
                                      < observedAt.timeIntervalSince1970
                            else { return .keep }
                            return .delete
                        }
                    }
                }

                if event == "SubagentStop", identity.childID != nil {
                    let edge = observedAt.timeIntervalSince1970
                    try storage.mutate(id: parent.encoded, observedAt: edge) { previous in
                        guard var record = previous, (record.familyEdgeAt ?? -.infinity) < edge
                        else { return .keep }
                        record.familyEdgeAt = edge
                        return .replace(record)
                    }
                }

                if event == "SubagentStop", payload.hasBackgroundTaskSnapshot {
                    try reconcileStoppedParent(
                        id: parent.encoded,
                        remainingWork: payload.backgroundWork(excludingTaskID: identity.childID),
                        hasSessionCrons: payload.hasSessionCrons,
                        observedAt: observedAt, storage: storage
                    )
                }
            }
        } else {
            try applyRecord(
                id: sessionID, effect: effect, event: event, payload: payload,
                agent: agent, agentPID: agentPID, observedAt: observedAt, storage: storage
            )
        }
    }

    public static func isWaitingOnBackgroundWork(_ record: SessionRecord) -> Bool {
        record.state == .working && (
            record.lastEvent == "Stop" || SessionWorkDetail.isMonitoring(record.detail)
        )
    }

    private static func reconcileStoppedParent(
        id: String, remainingWork: HookPayload.BackgroundWork, hasSessionCrons: Bool,
        observedAt: Date, storage: SessionStorage
    ) throws {
        try storage.mutate(id: id, observedAt: observedAt.timeIntervalSince1970) { previous in
            guard var record = previous, isWaitingOnBackgroundWork(record) else { return .keep }
            switch remainingWork {
            case .agent:
                record.updatedAt = observedAt
                record.eventObservedAt = observedAt.timeIntervalSince1970
                return .replace(record)
            case .shellOnly:
                record.detail = SessionWorkDetail.backgroundShell
                record.lastEvent = "SubagentStop"
                record.updatedAt = observedAt
                record.eventObservedAt = observedAt.timeIntervalSince1970
                return .replace(record)
            case .none where hasSessionCrons:
                record.detail = SessionWorkDetail.scheduledTasks
                record.lastEvent = "SubagentStop"
                record.updatedAt = observedAt
                record.eventObservedAt = observedAt.timeIntervalSince1970
                return .replace(record)
            case .none:
                let transition = SessionStateTransition.resolve(
                    previous: record, newState: .idle, now: observedAt
                )
                record.accumulatedWorkingTime = SessionTimeline.accumulatedWorkingTime(
                    previous: record, now: observedAt
                )
                record.state = .idle
                record.detail = nil
                record.lastEvent = "SubagentStop"
                record.updatedAt = observedAt
                record.eventObservedAt = observedAt.timeIntervalSince1970
                record.stateChangedAt = transition.changedAt
                record.stateTransitionID = transition.id
                return .replace(record)
            }
        }
    }

    private static func applyRecord(
        id: String, effect: HookEffect, event: String, payload: HookPayload,
        agent: AgentID, agentPID: Int32?, observedAt: Date, storage: SessionStorage,
        reopenedAt: TimeInterval? = nil, staleChildCutoff: TimeInterval? = nil
    ) throws {
        try storage.mutate(
            id: id,
            observedAt: observedAt.timeIntervalSince1970
        ) { previous in
            if let previousObservedAt = previous?.eventObservedAt,
               previousObservedAt > observedAt.timeIntervalSince1970,
               !(agent == .qwen && event == "PreToolUse"
                   && previous?.state == .idle && previous?.lastEvent == "Notification"
                   && previousObservedAt - observedAt.timeIntervalSince1970 < 1) {
                return .keep
            }

            if agent == .qwen, event == "Notification",
               payload.notificationType == "idle_prompt",
               previous?.state == .working, previous?.lastEvent == "PreToolUse" {
                return .keep
            }

            if [.copilot, .gemini, .qwen, .kimi].contains(agent),
               event == "SessionStart",
               previous?.state.isInTurn == true {
                return .keep
            }

            if previous?.state == .idle,
               (agent == .kimi && event == "UserInputResolved")
                || (agent == .cursor && event == "PostToolUse") {
                return .keep
            }

            if agent == .claude,
               event == "PostCompact"
                || (event == "Notification" && payload.notificationType == "idle_prompt"),
               let previous, isWaitingOnBackgroundWork(previous) {
                return .keep
            }

            if event == "Notification",
               case .set(.waiting, SessionWaitDetail.approval) = effect,
               previous?.state == .waiting,
               previous?.detail == SessionWaitDetail.question {
                return .keep
            }

            switch effect {
            case .end:
                return .delete
            case .set(let state, let detail):
                let transition = SessionStateTransition.resolve(
                    previous: previous,
                    newState: state,
                    now: observedAt
                )
                return .replace(SessionRecord(
                    id: id,
                    tool: agent.rawValue,
                    state: state,
                    detail: detail,
                    cwd: payload.cwd ?? FileManager.default.currentDirectoryPath,
                    pid: agentPID ?? previous?.pid.flatMap {
                        KillZeroLiveness().isAlive(pid: $0) ? $0 : nil
                    },
                    updatedAt: observedAt,
                    lastEvent: event,
                    startedAt: SessionTimeline.startedAt(previous: previous, now: observedAt),
                    accumulatedWorkingTime: SessionTimeline.accumulatedWorkingTime(
                        previous: previous,
                        now: observedAt
                    ),
                    stateChangedAt: transition.changedAt,
                    stateTransitionID: transition.id,
                    eventObservedAt: observedAt.timeIntervalSince1970,
                    reopenedAt: reopenedAt ?? previous?.reopenedAt,
                    promptObservedAt: event == "UserPromptSubmit"
                        ? observedAt.timeIntervalSince1970 : previous?.promptObservedAt,
                    staleChildCutoff: staleChildCutoff ?? previous?.staleChildCutoff,
                    familyEdgeAt: previous?.familyEdgeAt,
                    copilotHome: agent == .copilot
                        ? CopilotHooks.hooksURL().deletingLastPathComponent()
                            .deletingLastPathComponent().path : nil
                ))
            }
        }
    }
}
