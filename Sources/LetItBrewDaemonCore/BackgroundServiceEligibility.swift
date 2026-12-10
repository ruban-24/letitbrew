import Foundation

public enum BackgroundServiceEligibility {
    public static let productionAppIdentifier = "com.ruban24.letitbrew"
    public static let developmentAppIdentifier = "com.ruban24.letitbrew.dev"
    public static let expectedTeamIdentifier = "MV2UL94MDC"

    public static func mayManageBackgroundServices(
        bundleURL: URL,
        bundleIdentifier: String?
    ) -> Bool {
        let resolved = bundleURL.resolvingSymlinksInPath().standardizedFileURL
        let applications = URL(fileURLWithPath: "/Applications", isDirectory: true)
            .resolvingSymlinksInPath().standardizedFileURL

        guard resolved.deletingLastPathComponent() == applications,
              resolved.pathExtension == "app"
        else { return false }

        return bundleIdentifier == productionAppIdentifier
            || bundleIdentifier == developmentAppIdentifier
    }

    public static func mayManageBackgroundServices(
        bundleURL: URL,
        bundleIdentifier: String?,
        signingIdentity: RuntimeSigningIdentity
    ) -> Bool {
        guard mayManageBackgroundServices(
            bundleURL: bundleURL,
            bundleIdentifier: bundleIdentifier
        ), let bundleIdentifier else {
            return false
        }
        return signingIdentity.identifier == bundleIdentifier
            && signingIdentity.teamIdentifier == expectedTeamIdentifier
    }
}
