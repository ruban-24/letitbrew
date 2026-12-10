import Foundation

public struct DaemonHoldRequestToken: Equatable, Sendable {
    fileprivate let connectionGeneration: UInt64
    fileprivate let requestID: UInt64
}

private struct DaemonHoldRequest: Sendable {
    let token: DaemonHoldRequestToken
    let desiredHold: Bool
    let startedAt: Date
}

public struct DaemonHoldRequestState: Sendable {
    private var connectionGeneration: UInt64 = 0
    private var nextRequestID: UInt64 = 0
    private var currentRequest: DaemonHoldRequest?

    public private(set) var confirmedHold: Bool?
    public private(set) var releaseConfirmationRequired = false

    public init() {}

    public var isInFlight: Bool {
        currentRequest != nil
    }

    public var isReleaseConfirmed: Bool {
        confirmedHold == false && !releaseConfirmationRequired
    }

    public mutating func replaceConnection() {
        if currentRequest != nil {
            releaseConfirmationRequired = true
        }
        connectionGeneration &+= 1
        currentRequest = nil
        confirmedHold = nil
    }

    public mutating func beginRequest(
        desiredHold: Bool,
        at startedAt: Date
    ) -> DaemonHoldRequestToken? {
        guard currentRequest == nil else { return nil }
        nextRequestID &+= 1
        let token = DaemonHoldRequestToken(
            connectionGeneration: connectionGeneration,
            requestID: nextRequestID
        )
        currentRequest = DaemonHoldRequest(
            token: token,
            desiredHold: desiredHold,
            startedAt: startedAt
        )
        if desiredHold || confirmedHold != false {
            releaseConfirmationRequired = true
        }
        return token
    }

    @discardableResult
    public mutating func complete(
        _ token: DaemonHoldRequestToken,
        succeeded: Bool
    ) -> Bool {
        guard let request = currentRequest, request.token == token else { return false }
        currentRequest = nil
        guard succeeded else {
            confirmedHold = nil
            releaseConfirmationRequired = true
            return true
        }
        confirmedHold = request.desiredHold
        releaseConfirmationRequired = request.desiredHold
        return true
    }

    @discardableResult
    public mutating func expireRequestIfTimedOut(
        at now: Date,
        timeout: TimeInterval
    ) -> Bool {
        guard let request = currentRequest,
              now.timeIntervalSince(request.startedAt) >= timeout
        else { return false }
        currentRequest = nil
        confirmedHold = nil
        releaseConfirmationRequired = true
        return true
    }

    public mutating func prepareReleaseRetry(
        at now: Date,
        timeout: TimeInterval
    ) -> Bool {
        if currentRequest != nil {
            return expireRequestIfTimedOut(at: now, timeout: timeout)
        }
        return releaseConfirmationRequired
    }
}
