import Foundation
import LetItBrewCore
import LetItBrewDaemonCore

enum DaemonConnectionFailure: LocalizedError {
    case unsignedApp
    case invalidAppIdentifier
    case invalidEmbeddedDaemon(String)
    case unavailable(String)
    case holdRefused(String)
    case transportUnreachable(domain: String, code: Int, message: String)
    case incompatibleVersion(expected: Int, received: Int)
    case legacyOrUnidentified(receivedProtocol: Int?)
    case staleBuild(
        expected: LetItBrewDaemonBuildIdentity,
        received: LetItBrewDaemonBuildIdentity
    )
    case reconciliationBlocked(String)
    case handshakeTimedOut
    case handshakeAlreadyStarted
    case handshakeRequired
    case upgradePreparationFailed(String)
    case invalidUpgradeBaseline(Int)

    var errorDescription: String? {
        switch self {
        case .unsignedApp:
            "Snoozy's Apple signing identity could not be read."
        case .invalidAppIdentifier:
            "Snoozy's closed-lid service identifier could not be derived from the app signature."
        case .invalidEmbeddedDaemon(let message):
            "Snoozy's built-in closed-lid service could not be verified: \(message)"
        case .unavailable(let message), .holdRefused(let message):
            "The closed-lid service is unavailable: \(message)"
        case .transportUnreachable(_, _, let message):
            "The closed-lid service is unavailable: \(message)"
        case .incompatibleVersion(let expected, let received):
            "The closed-lid service uses protocol v\(received); this app requires v\(expected)."
        case .legacyOrUnidentified(let receivedProtocol):
            if let receivedProtocol {
                "The running protocol-v\(receivedProtocol) closed-lid service does not identify its exact build."
            } else {
                "The running closed-lid service does not identify its exact build."
            }
        case .staleBuild(let expected, let received):
            "The running closed-lid service is \(received.versionDescription) [\(received.codeDirectoryHash)]; this app contains \(expected.versionDescription) [\(expected.codeDirectoryHash)]."
        case .reconciliationBlocked(let message):
            "The closed-lid service could not reconcile its prior power state: \(message)"
        case .handshakeTimedOut:
            "The closed-lid service handshake timed out."
        case .handshakeAlreadyStarted:
            "The closed-lid service handshake was already started."
        case .handshakeRequired:
            "The closed-lid service handshake has not completed."
        case .upgradePreparationFailed(let message):
            "The closed-lid service refused upgrade preparation: \(message)"
        case .invalidUpgradeBaseline(let value):
            "The closed-lid service returned an invalid SleepDisabled baseline (\(value))."
        }
    }
}

private final class DaemonCompletionGate: @unchecked Sendable {
    private let lock = NSLock()
    private var completed = false

    func runOnce(_ operation: () -> Void) {
        lock.lock()
        guard !completed else {
            lock.unlock()
            return
        }
        completed = true
        lock.unlock()
        operation()
    }
}

private final class DaemonServiceTransportProbe: @unchecked Sendable {
    private let connection: NSXPCConnection
    private let gate = DaemonCompletionGate()
    private let timeout: TimeInterval
    private let completion: @Sendable (Result<Void, Error>) -> Void

    init(
        machServiceName: String,
        timeout: TimeInterval,
        completion: @escaping @Sendable (Result<Void, Error>) -> Void
    ) {
        connection = NSXPCConnection(
            machServiceName: machServiceName,
            options: .privileged
        )
        self.timeout = timeout
        self.completion = completion
    }

    func start() {
        connection.remoteObjectInterface = NSXPCInterface(
            with: LetItBrewDaemonXPCProtocol.self
        )
        connection.interruptionHandler = { [self] in
            finish(.failure(DaemonConnectionFailure.transportUnreachable(
                domain: NSCocoaErrorDomain,
                code: NSXPCConnectionInterrupted,
                message: "The closed-lid service interrupted the presence check."
            )))
        }
        connection.resume()

        guard let proxy = connection.remoteObjectProxyWithErrorHandler({ [self] error in
            let underlying = error as NSError
            finish(.failure(DaemonConnectionFailure.transportUnreachable(
                domain: underlying.domain,
                code: underlying.code,
                message: underlying.localizedDescription
            )))
        }) as? LetItBrewDaemonXPCProtocol else {
            finish(.failure(DaemonConnectionFailure.unavailable(
                "Invalid XPC interface during the presence check."
            )))
            return
        }

        DispatchQueue.global(qos: .userInitiated).asyncAfter(
            deadline: .now() + max(0.1, timeout)
        ) { [self] in
            finish(.failure(DaemonConnectionFailure.handshakeTimedOut))
        }
        proxy.protocolVersion { [self] _ in finish(.success(())) }
    }

    private func finish(_ result: Result<Void, Error>) {
        gate.runOnce {
            connection.interruptionHandler = nil
            connection.invalidate()
            completion(result)
        }
    }
}

final class DaemonConnection: @unchecked Sendable {
    typealias Completion = @Sendable (Result<Void, Error>) -> Void
    typealias HandshakeCompletion = @Sendable (
        Result<LetItBrewDaemonBuildIdentity, Error>
    ) -> Void
    typealias UpgradePreparationCompletion = @Sendable (Result<Bool, Error>) -> Void

    private let lock = NSLock()
    private let connection: NSXPCConnection
    private let expectedBuild: LetItBrewDaemonBuildIdentity
    private var compatible = false
    private var upgradePreparationAuthorized = false
    private var connectStarted = false

    init() throws {
        let identities = try Self.validatedIdentities()
        let daemonIdentity = identities.daemon

        let connection = NSXPCConnection(
            machServiceName: daemonIdentity.identifier,
            options: .privileged
        )
        connection.remoteObjectInterface = NSXPCInterface(
            with: LetItBrewDaemonXPCProtocol.self
        )
        connection.setCodeSigningRequirement(daemonIdentity.codeSigningRequirement)
        self.connection = connection
        expectedBuild = identities.expectedBuild
        connection.interruptionHandler = { [weak self] in
            self?.clearAuthorization()
        }
        connection.invalidationHandler = { [weak self] in
            self?.clearAuthorization()
        }
    }

    static func expectedBuildIdentity() throws -> LetItBrewDaemonBuildIdentity {
        try validatedIdentities().expectedBuild
    }

    var expectedBuildIdentity: LetItBrewDaemonBuildIdentity {
        expectedBuild
    }

    static func probeServiceTransport(
        machServiceName: String,
        timeout: TimeInterval = 1,
        completion: @escaping Completion
    ) {
        DaemonServiceTransportProbe(
            machServiceName: machServiceName,
            timeout: timeout,
            completion: completion
        ).start()
    }

    private static func validatedIdentities() throws -> (
        daemon: RuntimeSigningIdentity,
        expectedBuild: LetItBrewDaemonBuildIdentity
    ) {
        let appIdentity: RuntimeSigningIdentity
        do {
            appIdentity = try RuntimeSigningIdentity.validatedCurrent()
        } catch {
            throw DaemonConnectionFailure.unavailable(error.localizedDescription)
        }
        let daemonIdentity = RuntimeSigningIdentity(
            identifier: appIdentity.identifier + ".daemon",
            teamIdentifier: appIdentity.teamIdentifier
        )
        guard daemonIdentity.appClientIdentity() == appIdentity else {
            throw DaemonConnectionFailure.invalidAppIdentifier
        }

        let daemonURL = Bundle.main.bundleURL.appendingPathComponent(
            "Contents/Library/LaunchServices/SnoozyDaemon",
            isDirectory: false
        )
        let embeddedCode: RuntimeSignedCodeIdentity
        do {
            embeddedCode = try RuntimeSigningIdentity.validatedCode(
                executableURL: daemonURL
            )
        } catch {
            throw DaemonConnectionFailure.invalidEmbeddedDaemon(
                error.localizedDescription
            )
        }
        guard embeddedCode.signingIdentity.identifier == daemonIdentity.identifier,
              embeddedCode.signingIdentity.teamIdentifier == daemonIdentity.teamIdentifier,
              let expectedBuild = LetItBrewDaemonBuildIdentity(
                marketingVersion: Bundle.main.object(
                    forInfoDictionaryKey: "CFBundleShortVersionString"
                ) as? String,
                buildVersion: Bundle.main.object(
                    forInfoDictionaryKey: "CFBundleVersion"
                ) as? String,
                codeDirectoryHash: embeddedCode.codeDirectoryHash
              )
        else {
            throw DaemonConnectionFailure.invalidEmbeddedDaemon(
                "Its identifier, Team ID, version, build, or Code Directory hash does not match the app."
            )
        }

        return (daemonIdentity, expectedBuild)
    }

    func connect(
        timeout: TimeInterval = 5,
        completion: @escaping HandshakeCompletion
    ) {
        guard withLock({
            guard !connectStarted else { return false }
            connectStarted = true
            return true
        }) else {
            completion(.failure(DaemonConnectionFailure.handshakeAlreadyStarted))
            return
        }

        let gate = DaemonCompletionGate()
        let finish: @Sendable (Result<LetItBrewDaemonBuildIdentity, Error>) -> Void = {
            [weak self] result in
            gate.runOnce {
                let succeeded: Bool
                if case .success = result { succeeded = true } else { succeeded = false }
                let mayPrepareStale = Self.isAuthenticatedStaleBuild(result)
                self?.withLock {
                    self?.compatible = succeeded
                    self?.upgradePreparationAuthorized = succeeded || mayPrepareStale
                }
                if !succeeded && !mayPrepareStale {
                    self?.connection.invalidate()
                }
                completion(result)
            }
        }

        connection.resume()
        guard let versionProxy = proxy(errorHandler: { error in
            let underlying = error as NSError
            finish(.failure(DaemonConnectionFailure.transportUnreachable(
                domain: underlying.domain,
                code: underlying.code,
                message: underlying.localizedDescription
            )))
        }) else {
            finish(.failure(DaemonConnectionFailure.unavailable("Invalid XPC interface.")))
            return
        }

        DispatchQueue.global(qos: .userInitiated).asyncAfter(
            deadline: .now() + max(0.1, timeout)
        ) {
            finish(.failure(DaemonConnectionFailure.handshakeTimedOut))
        }

        versionProxy.protocolVersion { [weak self, expectedBuild] protocolVersion in
            guard protocolVersion == LetItBrewDaemonProtocolVersion.current else {
                finish(.failure(DaemonConnectionFailure.incompatibleVersion(
                    expected: LetItBrewDaemonProtocolVersion.current,
                    received: protocolVersion
                )))
                return
            }
            guard let self,
                  let handshakeProxy = self.proxy(errorHandler: { _ in
                      finish(.failure(DaemonConnectionFailure.legacyOrUnidentified(
                          receivedProtocol: protocolVersion
                      )))
                  })
            else {
                finish(.failure(DaemonConnectionFailure.legacyOrUnidentified(
                    receivedProtocol: protocolVersion
                )))
                return
            }

            handshakeProxy.daemonHandshake {
                protocolVersion,
                marketingVersion,
                buildVersion,
                codeDirectoryHash,
                reconciliationReady,
                reconciliationMessage in
                let compatibility = LetItBrewDaemonHandshakeCompatibility.evaluate(
                    expectedBuild: expectedBuild,
                    receivedProtocol: protocolVersion,
                    receivedMarketingVersion: marketingVersion,
                    receivedBuildVersion: buildVersion,
                    receivedCodeDirectoryHash: codeDirectoryHash,
                    reconciliationReady: reconciliationReady,
                    reconciliationMessage: reconciliationMessage
                )
                switch compatibility {
                case .compatible:
                    finish(.success(expectedBuild))
                case .reconciliationBlocked(let message):
                    finish(.failure(DaemonConnectionFailure.reconciliationBlocked(message)))
                case .incompatibleProtocol(let expected, let received):
                    finish(.failure(DaemonConnectionFailure.incompatibleVersion(
                        expected: expected,
                        received: received
                    )))
                case .legacyOrUnidentified(let receivedProtocol):
                    finish(.failure(DaemonConnectionFailure.legacyOrUnidentified(
                        receivedProtocol: receivedProtocol
                    )))
                case .staleBuild(let expected, let received):
                    finish(.failure(DaemonConnectionFailure.staleBuild(
                        expected: expected,
                        received: received
                    )))
                }
            }
        }
    }

    func prepareForUpgrade(
        timeout: TimeInterval = 5,
        completion: @escaping UpgradePreparationCompletion
    ) {
        guard withLock({ upgradePreparationAuthorized }) else {
            completion(.failure(DaemonConnectionFailure.handshakeRequired))
            return
        }
        let gate = DaemonCompletionGate()
        let finish: @Sendable (Result<Bool, Error>) -> Void = { result in
            gate.runOnce { completion(result) }
        }
        guard let proxy = proxy(errorHandler: { error in
            finish(.failure(DaemonConnectionFailure.unavailable(
                error.localizedDescription
            )))
        }) else {
            finish(.failure(DaemonConnectionFailure.unavailable(
                "Invalid XPC interface."
            )))
            return
        }
        DispatchQueue.global(qos: .userInitiated).asyncAfter(
            deadline: .now() + max(0.1, timeout)
        ) {
            finish(.failure(DaemonConnectionFailure.handshakeTimedOut))
        }
        proxy.prepareForUpgrade { succeeded, message, baseline in
            guard succeeded else {
                finish(.failure(DaemonConnectionFailure.upgradePreparationFailed(
                    message ?? "No reason was provided."
                )))
                return
            }
            guard baseline == 0 || baseline == 1 else {
                finish(.failure(DaemonConnectionFailure.invalidUpgradeBaseline(
                    baseline
                )))
                return
            }
            finish(.success(baseline == 1))
        }
    }

    func setLidClosedHold(_ enabled: Bool, completion: @escaping Completion) {
        guard withLock({ compatible }) else {
            completion(.failure(DaemonConnectionFailure.handshakeRequired))
            return
        }
        guard let proxy = proxy(errorHandler: { error in
            completion(.failure(DaemonConnectionFailure.unavailable(error.localizedDescription)))
        }) else {
            completion(.failure(DaemonConnectionFailure.unavailable("Invalid XPC interface.")))
            return
        }

        proxy.setLidClosedHold(enabled) { succeeded, message in
            if succeeded {
                completion(.success(()))
            } else {
                completion(.failure(DaemonConnectionFailure.holdRefused(
                    message ?? "The closed-lid service refused the hold."
                )))
            }
        }
    }

    typealias LowPowerCompletion = @Sendable (Result<Set<PowerModeSource>, Error>) -> Void

    func setLowPowerModeHold(_ enabled: Bool, completion: @escaping LowPowerCompletion) {
        guard withLock({ compatible }) else {
            completion(.failure(DaemonConnectionFailure.handshakeRequired))
            return
        }
        guard let proxy = proxy(errorHandler: { error in
            completion(.failure(DaemonConnectionFailure.unavailable(error.localizedDescription)))
        }) else {
            completion(.failure(DaemonConnectionFailure.unavailable("Invalid XPC interface.")))
            return
        }

        proxy.setLowPowerModeHold(enabled) { succeeded, message, personalSources in
            if succeeded {
                completion(.success(PowerModeSource.sources(fromMask: personalSources)))
            } else {
                completion(.failure(DaemonConnectionFailure.unavailable(
                    message ?? "The closed-lid service refused the Low Power Mode change."
                )))
            }
        }
    }

    func invalidate() {
        connection.invalidate()
    }

    private func proxy(
        errorHandler: @escaping @Sendable (Error) -> Void
    ) -> LetItBrewDaemonXPCProtocol? {
        connection.remoteObjectProxyWithErrorHandler(errorHandler)
            as? LetItBrewDaemonXPCProtocol
    }

    private static func isAuthenticatedStaleBuild(
        _ result: Result<LetItBrewDaemonBuildIdentity, Error>
    ) -> Bool {
        guard case .failure(let error) = result,
              let failure = error as? DaemonConnectionFailure,
              case .staleBuild = failure
        else {
            return false
        }
        return true
    }

    private func clearAuthorization() {
        withLock {
            compatible = false
            upgradePreparationAuthorized = false
        }
    }

    private func withLock<T>(_ operation: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return operation()
    }
}
