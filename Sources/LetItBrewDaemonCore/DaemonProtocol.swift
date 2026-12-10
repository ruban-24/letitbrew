import Foundation

public enum LetItBrewDaemonProtocolVersion {
    public static let current = 1
}

public struct LetItBrewDaemonBuildIdentity: Equatable, Sendable {
    public let marketingVersion: String
    public let buildVersion: String
    public let codeDirectoryHash: String

    public init?(
        marketingVersion: String?,
        buildVersion: String?,
        codeDirectoryHash: String?
    ) {
        guard let marketingVersion = Self.nonempty(marketingVersion),
              let buildVersion = Self.nonempty(buildVersion),
              let codeDirectoryHash = Self.normalizedHash(codeDirectoryHash)
        else {
            return nil
        }
        self.marketingVersion = marketingVersion
        self.buildVersion = buildVersion
        self.codeDirectoryHash = codeDirectoryHash
    }

    public var versionDescription: String {
        "\(marketingVersion) (\(buildVersion))"
    }

    private static func nonempty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func normalizedHash(_ value: String?) -> String? {
        guard let value = nonempty(value) else { return nil }
        let normalized = value.lowercased()
        guard normalized.count.isMultiple(of: 2),
              normalized.unicodeScalars.allSatisfy({ scalar in
                  switch scalar.value {
                  case 48...57, 97...102: true
                  default: false
                  }
              })
        else {
            return nil
        }
        return normalized
    }
}

public enum LetItBrewDaemonHandshakeCompatibility: Equatable, Sendable {
    case compatible
    case reconciliationBlocked(String)
    case incompatibleProtocol(expected: Int, received: Int)
    case legacyOrUnidentified(receivedProtocol: Int)
    case staleBuild(
        expected: LetItBrewDaemonBuildIdentity,
        received: LetItBrewDaemonBuildIdentity
    )

    public static func evaluate(
        expectedProtocol: Int = LetItBrewDaemonProtocolVersion.current,
        expectedBuild: LetItBrewDaemonBuildIdentity,
        receivedProtocol: Int,
        receivedMarketingVersion: String?,
        receivedBuildVersion: String?,
        receivedCodeDirectoryHash: String?,
        reconciliationReady: Bool,
        reconciliationMessage: String?
    ) -> Self {
        guard reconciliationReady else {
            let message = reconciliationMessage?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if let message, !message.isEmpty {
                return .reconciliationBlocked(message)
            }
            return .reconciliationBlocked(
                "The closed-lid service could not reconcile its prior sleep state."
            )
        }
        guard receivedProtocol == expectedProtocol else {
            return .incompatibleProtocol(
                expected: expectedProtocol,
                received: receivedProtocol
            )
        }
        guard let receivedBuild = LetItBrewDaemonBuildIdentity(
            marketingVersion: receivedMarketingVersion,
            buildVersion: receivedBuildVersion,
            codeDirectoryHash: receivedCodeDirectoryHash
        ) else {
            return .legacyOrUnidentified(receivedProtocol: receivedProtocol)
        }
        guard receivedBuild == expectedBuild else {
            return .staleBuild(expected: expectedBuild, received: receivedBuild)
        }
        return .compatible
    }
}

@objc public protocol LetItBrewDaemonXPCProtocol {
    func protocolVersion(withReply reply: @escaping (Int) -> Void)
    func daemonHandshake(
        withReply reply: @escaping (
            Int, String?, String?, String?, Bool, String?
        ) -> Void
    )
    func prepareForUpgrade(
        withReply reply: @escaping (Bool, String?, Int) -> Void
    )
    func setLidClosedHold(
        _ enabled: Bool,
        withReply reply: @escaping (Bool, String?) -> Void
    )
    func setLowPowerModeHold(
        _ enabled: Bool,
        withReply reply: @escaping (Bool, String?, Int) -> Void
    )
}
