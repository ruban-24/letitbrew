import Testing
@testable import LetItBrewAppCore

private let awaiting = DaemonRecoveryState.approvalRequired(message: "Turn on Snoozy in Login Items.")

private struct ContinuityCase: CustomTestStringConvertible, Sendable {
    let previous: DaemonRecoveryState
    let next: DaemonRecoveryState
    let trigger: DaemonRecoveryTrigger
    let shown: DaemonRecoveryState

    var testDescription: String {
        "\(previous) then \(next) on \(trigger) → \(shown)"
    }
}

private let progress: [DaemonRecoveryState] = [.checking, .restartingSupport]

private let silentFailures: [DaemonRecoveryState] = [
    .retryableFailure(.explicitSetupRequired(message: "Choose Set Up.")),
    .retryableFailure(.handshakeFailed(message: "XPC connection invalid")),
    .retryableFailure(.handshakeTimedOut),
]

private let decisiveOutcomes: [DaemonRecoveryState] = [
    .ready,
    .deferredUntilEnabled,
    .ineligible(message: "Run Snoozy from Applications."),
    .approvalRequired(message: "Newer instructions."),
    .finishingUpdate,
    .retryableFailure(.serviceStartFailed(message: "Launch failed")),
    .retryableFailure(.incompatibleProtocol(expected: 2, received: 1)),
]

private let allTriggers: [DaemonRecoveryTrigger] = [
    .automaticLaunch, .appActivated, .recheck, .userRequestedRetry, .userRequestedSetup,
]

private let everyTriggerRows: [ContinuityCase] = allTriggers.flatMap { trigger -> [ContinuityCase] in
    let held: [ContinuityCase] = progress.map {
        .init(previous: awaiting, next: $0, trigger: trigger, shown: awaiting)
    }
    let passed: [ContinuityCase] = decisiveOutcomes.map {
        .init(previous: awaiting, next: $0, trigger: trigger, shown: $0)
    }
    let notAwaiting: [ContinuityCase] = (progress + silentFailures + decisiveOutcomes).map {
        .init(previous: .checking, next: $0, trigger: trigger, shown: $0)
    }
    return held + passed + notAwaiting
}

private let silentFailureRows: [ContinuityCase] = silentFailures.flatMap { next -> [ContinuityCase] in
    let heldOnRecheck: [ContinuityCase] = [DaemonRecoveryTrigger.automaticLaunch, .appActivated, .recheck].map {
        .init(previous: awaiting, next: next, trigger: $0, shown: awaiting)
    }
    let shownOnClick: [ContinuityCase] = [DaemonRecoveryTrigger.userRequestedRetry, .userRequestedSetup].map {
        .init(previous: awaiting, next: next, trigger: $0, shown: next)
    }
    return heldOnRecheck + shownOnClick
}

private let couldNotStart = DaemonRecoveryState.retryableFailure(.handshakeFailed(message: "XPC connection invalid"))

private let settledCouldNotStartRows: [ContinuityCase] = (progress + silentFailures).flatMap { next -> [ContinuityCase] in
    let heldOnRecheck = ContinuityCase(previous: couldNotStart, next: next, trigger: .recheck, shown: couldNotStart)
    let shownOtherwise: [ContinuityCase] = [DaemonRecoveryTrigger.automaticLaunch, .appActivated, .userRequestedRetry, .userRequestedSetup].map {
        .init(previous: couldNotStart, next: next, trigger: $0, shown: next)
    }
    return [heldOnRecheck] + shownOtherwise
} + decisiveOutcomes.map {
    .init(previous: couldNotStart, next: $0, trigger: .recheck, shown: $0)
}

private let continuityTable: [ContinuityCase] = everyTriggerRows + silentFailureRows + settledCouldNotStartRows

@Test(arguments: continuityTable)
private func awaitingApprovalSurvivesProgressAndSilentAutomaticRechecks(_ row: ContinuityCase) {
    #expect(DaemonApprovalContinuity.shown(
        previous: row.previous,
        next: row.next,
        trigger: row.trigger
    ) == row.shown)
}

@Test func welcomeCardWaitsThroughSilentRechecksThenShowsAllowed() {
    var shown = DaemonRecoveryState.checking
    let recheckSequence: [DaemonRecoveryState] = [
        awaiting,
        .checking,
        .retryableFailure(.explicitSetupRequired(message: "Choose Set Up.")),
        .checking,
        .retryableFailure(.handshakeTimedOut),
        .checking,
        .ready,
    ]
    var cards: [WelcomeClosedLidStatus.State] = []
    for next in recheckSequence {
        shown = DaemonApprovalContinuity.shown(
            previous: shown,
            next: next,
            trigger: .automaticLaunch
        )
        cards.append(WelcomeClosedLidStatus.resolve(
            closedLidEnabled: true,
            recoveryState: shown
        ).state)
    }

    #expect(cards == [
        .waitingForApproval,
        .waitingForApproval,
        .waitingForApproval,
        .waitingForApproval,
        .waitingForApproval,
        .waitingForApproval,
        .allowed,
    ])
}

@Test func aRelaunchedCardWaitsForApprovalThenShowsAllowedWithoutAClick() {
    var shown = DaemonRecoveryState.checking
    let launchThenRechecks: [(DaemonRecoveryState, DaemonRecoveryTrigger)] = [
        (.checking, .automaticLaunch),
        (.restartingSupport, .automaticLaunch),
        (awaiting, .automaticLaunch),
        (.checking, .recheck),
        (.retryableFailure(.handshakeFailed(message: "XPC connection invalid")), .recheck),
        (.checking, .recheck),
        (.retryableFailure(.handshakeTimedOut), .recheck),
        (.checking, .recheck),
        (.ready, .recheck),
    ]
    var cards: [WelcomeClosedLidStatus.State] = []
    for (next, trigger) in launchThenRechecks {
        shown = DaemonApprovalContinuity.shown(previous: shown, next: next, trigger: trigger)
        cards.append(WelcomeClosedLidStatus.resolve(closedLidEnabled: true, recoveryState: shown).state)
    }

    #expect(cards == [
        .checking, .checking, .waitingForApproval,
        .waitingForApproval, .waitingForApproval, .waitingForApproval,
        .waitingForApproval, .waitingForApproval, .allowed,
    ])
}

@Test func aCouldNotStartCardShowsAllowedOnceARecheckFindsTheService() {
    var shown = couldNotStart
    var cards: [WelcomeClosedLidStatus.State] = []
    for next in [DaemonRecoveryState.checking, couldNotStart, .checking, .ready] {
        shown = DaemonApprovalContinuity.shown(previous: shown, next: next, trigger: .recheck)
        cards.append(WelcomeClosedLidStatus.resolve(closedLidEnabled: true, recoveryState: shown).state)
    }

    #expect(cards == [.problem, .problem, .problem, .allowed])
}

@Test(arguments: [
    (DaemonRecoveryState.approvalRequired(message: "Allow"), true),
    (.retryableFailure(.handshakeFailed(message: "XPC connection invalid")), true),
    (.retryableFailure(.handshakeTimedOut), true),
    (.retryableFailure(.explicitSetupRequired(message: "Choose Set Up.")), false),
    (.retryableFailure(.serviceStartFailed(message: "Launch failed")), false),
    (.ready, false),
    (.checking, false),
    (.deferredUntilEnabled, false),
    (.ineligible(message: "Run Snoozy from Applications."), false),
])
func onlyAWaitingOrSilentServiceIsRechecked(state: DaemonRecoveryState, rechecks: Bool) {
    #expect(DaemonApprovalContinuity.awaitsRecheck(state) == rechecks)
}
