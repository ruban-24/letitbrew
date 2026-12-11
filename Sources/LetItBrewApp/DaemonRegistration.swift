import Foundation
import ServiceManagement
import LetItBrewAppCore
import LetItBrewDaemonCore

enum DaemonRegistrationFailure: LocalizedError {
    case ineligibleLocation
    case missingBundleIdentifier
    case invalidSigningIdentity(String)

    var errorDescription: String? {
        switch self {
        case .ineligibleLocation:
            "Refusing to manage the closed-lid service unless this signed app is installed directly in /Applications."
        case .missingBundleIdentifier:
            "The app bundle identifier is missing."
        case .invalidSigningIdentity(let message):
            "Snoozy's signing identity could not be verified: \(message)"
        }
    }
}

enum DaemonRegistration {
    static func register(
        bundleURL: URL = Bundle.main.bundleURL,
        bundleIdentifier: String? = Bundle.main.bundleIdentifier
    ) throws {
        let service = try eligibleService(
            bundleURL: bundleURL,
            bundleIdentifier: bundleIdentifier
        )
        try service.register()
    }

    static func unregister(
        bundleURL: URL = Bundle.main.bundleURL,
        bundleIdentifier: String? = Bundle.main.bundleIdentifier
    ) throws {
        let service = try eligibleService(
            bundleURL: bundleURL,
            bundleIdentifier: bundleIdentifier
        )
        try service.unregister()
    }

    static func unregisterAndWait(
        bundleURL: URL = Bundle.main.bundleURL,
        bundleIdentifier: String? = Bundle.main.bundleIdentifier
    ) async throws {
        let service = try eligibleService(
            bundleURL: bundleURL,
            bundleIdentifier: bundleIdentifier
        )
        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, any Error>) in
            service.unregister { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            }
        }
    }

    static func refresh(
        bundleURL: URL = Bundle.main.bundleURL,
        bundleIdentifier: String? = Bundle.main.bundleIdentifier
    ) async throws {
        do {
            try await unregisterAndWait(
                bundleURL: bundleURL,
                bundleIdentifier: bundleIdentifier
            )
        } catch where disposition(of: error) == .alreadyUnregistered {
        }
        try register(bundleURL: bundleURL, bundleIdentifier: bundleIdentifier)
    }

    static func status(
        bundleURL: URL = Bundle.main.bundleURL,
        bundleIdentifier: String? = Bundle.main.bundleIdentifier
    ) -> DaemonServiceRegistrationStatus {
        guard let service = try? eligibleService(
            bundleURL: bundleURL,
            bundleIdentifier: bundleIdentifier
        ) else { return .notRegistered }
        switch service.status {
        case .enabled: return .enabled
        case .requiresApproval: return .requiresApproval
        case .notFound: return .notFound
        case .notRegistered: return .notRegistered
        @unknown default: return .notRegistered
        }
    }

    static func disposition(of error: Error) -> DaemonRegistrationErrorDisposition {
        let error = error as NSError
        return DaemonRegistrationErrorClassifier.disposition(
            domain: error.domain,
            code: error.code,
            launchDeniedByUserCode: Int(kSMErrorLaunchDeniedByUser),
            jobNotFoundCode: Int(kSMErrorJobNotFound),
            alreadyRegisteredCode: Int(kSMErrorAlreadyRegistered)
        )
    }

    private static func eligibleService(
        bundleURL: URL,
        bundleIdentifier: String?
    ) throws -> SMAppService {
        let signingIdentity: RuntimeSigningIdentity
        do {
            signingIdentity = try RuntimeSigningIdentity.validatedCurrent()
        } catch {
            throw DaemonRegistrationFailure.invalidSigningIdentity(
                error.localizedDescription
            )
        }
        guard BackgroundServiceEligibility.mayManageBackgroundServices(
            bundleURL: bundleURL,
            bundleIdentifier: bundleIdentifier,
            signingIdentity: signingIdentity
        ) else {
            throw DaemonRegistrationFailure.ineligibleLocation
        }
        guard let bundleIdentifier else {
            throw DaemonRegistrationFailure.missingBundleIdentifier
        }

        return SMAppService.daemon(
            plistName: bundleIdentifier + ".daemon.plist"
        )
    }
}
