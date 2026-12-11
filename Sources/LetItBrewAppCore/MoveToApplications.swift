import Foundation

public enum MoveToApplicationsStage: Equatable, Sendable {
    case copying
    case opening
}

public enum MoveToApplicationsOutcome: Equatable, Sendable {
    case askToReplace
    case quitOtherCopyFirst
    case opened
}

public struct MoveToApplicationsFailure: Error, Equatable, Sendable {
    public let stage: MoveToApplicationsStage

    public init(stage: MoveToApplicationsStage) {
        self.stage = stage
    }

    public var message: String {
        switch stage {
        case .copying:
            "Snoozy couldn't copy itself to Applications. Drag it there in Finder instead."
        case .opening:
            "Snoozy is in Applications now but didn't open. Open it from your Applications folder."
        }
    }
}

public protocol MoveToApplicationsOperations: Sendable {
    func itemExists(at url: URL) -> Bool
    func appIsRunning(at url: URL) -> Bool
    func copyApp(from source: URL, to destination: URL) throws
    func trashItem(at url: URL) throws
    func moveItem(from source: URL, to destination: URL) throws
    func removeItem(at url: URL)
    func openApp(at url: URL) async throws
    func detachVolumeWhenThisCopyQuits(_ volume: URL) throws
}

public enum MoveToApplications {
    public static func run(
        _ plan: MoveToApplicationsPlan,
        replacingExisting: Bool,
        operations: some MoveToApplicationsOperations,
        progress: @Sendable (MoveToApplicationsStage) async -> Void
    ) async throws -> MoveToApplicationsOutcome {
        guard case .moveFromDiskImage = plan.screen else {
            throw MoveToApplicationsFailure(stage: .copying)
        }
        let destination = plan.destination
        let replaces = operations.itemExists(at: destination)
        if replaces {
            guard replacingExisting else { return .askToReplace }
            if operations.appIsRunning(at: destination) { return .quitOtherCopyFirst }
        }
        let folder = destination.deletingLastPathComponent()
        let staging = folder.appendingPathComponent(".\(destination.lastPathComponent).moving")
        let setAside = folder.appendingPathComponent(".\(destination.lastPathComponent).\(UUID().uuidString).replaced")
        await progress(.copying)
        operations.removeItem(at: staging)
        do {
            try operations.copyApp(from: plan.source, to: staging)
            if replaces { try operations.moveItem(from: destination, to: setAside) }
        } catch {
            operations.removeItem(at: staging)
            throw MoveToApplicationsFailure(stage: .copying)
        }
        do {
            try operations.moveItem(from: staging, to: destination)
        } catch {
            if replaces { try? operations.moveItem(from: setAside, to: destination) }
            operations.removeItem(at: staging)
            throw MoveToApplicationsFailure(stage: .copying)
        }
        if replaces { try? operations.trashItem(at: setAside) }
        await progress(.opening)
        return try await reopen(plan, operations: operations)
    }

    public static func reopen(
        _ plan: MoveToApplicationsPlan,
        operations: some MoveToApplicationsOperations
    ) async throws -> MoveToApplicationsOutcome {
        guard case let .moveFromDiskImage(volume) = plan.screen else {
            throw MoveToApplicationsFailure(stage: .opening)
        }
        do {
            try await operations.openApp(at: plan.destination)
        } catch {
            throw MoveToApplicationsFailure(stage: .opening)
        }
        try? operations.detachVolumeWhenThisCopyQuits(volume)
        return .opened
    }
}
