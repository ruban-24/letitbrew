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
        guard case let .moveFromDiskImage(volume) = plan.screen else {
            throw MoveToApplicationsFailure(stage: .copying)
        }
        let destination = plan.destination
        let replaces = operations.itemExists(at: destination)
        if replaces {
            guard replacingExisting else { return .askToReplace }
            if operations.appIsRunning(at: destination) { return .quitOtherCopyFirst }
        }
        let staging = destination.deletingLastPathComponent()
            .appendingPathComponent(".\(destination.lastPathComponent).\(UUID().uuidString)")
        await progress(.copying)
        do {
            try operations.copyApp(from: plan.source, to: staging)
            if replaces { try operations.trashItem(at: destination) }
            try operations.moveItem(from: staging, to: destination)
        } catch {
            operations.removeItem(at: staging)
            throw MoveToApplicationsFailure(stage: .copying)
        }
        await progress(.opening)
        do {
            try await operations.openApp(at: destination)
        } catch {
            throw MoveToApplicationsFailure(stage: .opening)
        }
        try? operations.detachVolumeWhenThisCopyQuits(volume)
        return .opened
    }
}
