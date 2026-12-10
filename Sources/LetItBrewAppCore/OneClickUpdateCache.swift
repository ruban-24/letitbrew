import Foundation

public enum OneClickUpdateCache {
    public static func prepareUpdatesBase(
        inAppCache appCache: URL,
        fileManager: FileManager = .default
    ) throws -> URL {
        let base = appCache.appendingPathComponent("Updates", isDirectory: true)
        try fileManager.createDirectory(
            at: base,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        return base
    }
}
