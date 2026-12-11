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
    .automaticLaunch, .userRequestedRetry, .userRequestedSetup,
]

private let continuityTable: [ContinuityCase] =
    allTriggers.flatMap { trigger in
        progress.map {
            .init(previous: awaiting, next: $0, trigger: trigger, shown: awaiting)
        }
        + decisiveOutcomes.map {
            .init(previous: awaiting, next: $0, trigger: trigger, shown: $0)
        }
        + (progress + silentFailures + decisiveOutcomes).map {
            .init(previous: .checking, next: $0, trigger: trigger, shown: $0)
        }
    }
    + silentFailures.map {
        .init(previous: awaiting, next: $0, trigger: .automaticLaunch, shown: awaiting)
    }
    + silentFailures.flatMap { next in
        [DaemonRecoveryTrigger.userRequestedRetry, .userRequestedSetup].map {
            .init(previous: awaiting, next: next, trigger: $0, shown: next)
        }
    }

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
