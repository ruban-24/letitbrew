import Foundation

public struct HookInstallReport: Equatable, Sendable {
    public var healthy: Set<String> = []
    public var missing: Set<String> = []
    public var stale: Set<String> = []
    public var duplicated: Set<String> = []
    public var orphaned: Set<String> = []

    public init() {}

    public var isHealthy: Bool {
        missing.isEmpty && stale.isEmpty && duplicated.isEmpty && orphaned.isEmpty
    }

    public var isAbsent: Bool {
        healthy.isEmpty && stale.isEmpty && duplicated.isEmpty && orphaned.isEmpty
    }
}
