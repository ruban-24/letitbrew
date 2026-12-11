import Foundation

public enum MoveToApplicationsScreen: Equatable, Sendable {
    case moveFromDiskImage(volume: URL)
    case dragToApplications
}

public struct MoveToApplicationsPlan: Equatable, Sendable {
    public let screen: MoveToApplicationsScreen
    public let source: URL
    public let destination: URL

    public static func make(
        app: URL,
        diskImageMountPoints: [URL],
        applicationsFolder: URL = URL(fileURLWithPath: "/Applications", isDirectory: true)
    ) -> MoveToApplicationsPlan {
        let appComponents = app.standardizedFileURL.pathComponents
        let volume = diskImageMountPoints
            .filter { mountPoint in
                let components = mountPoint.standardizedFileURL.pathComponents
                return components.count < appComponents.count
                    && Array(appComponents.prefix(components.count)) == components
            }
            .max { $0.pathComponents.count < $1.pathComponents.count }
        return MoveToApplicationsPlan(
            screen: volume.map { .moveFromDiskImage(volume: $0) } ?? .dragToApplications,
            source: app,
            destination: applicationsFolder.appendingPathComponent(app.lastPathComponent)
        )
    }

    public static func diskImageMountPoints(hdiutilInfo: Data) -> [URL] {
        guard let info = try? PropertyListSerialization.propertyList(from: hdiutilInfo, format: nil)
                as? [String: Any],
              let images = info["images"] as? [[String: Any]]
        else { return [] }
        return images
            .flatMap { $0["system-entities"] as? [[String: Any]] ?? [] }
            .compactMap { $0["mount-point"] as? String }
            .map { URL(fileURLWithPath: $0, isDirectory: true) }
    }
}
