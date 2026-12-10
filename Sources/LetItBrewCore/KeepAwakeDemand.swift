import Darwin
import Foundation

public enum KeepAwakeDemand: Equatable, Sendable {
    case hold(HoldRecord)
    case manualSession(deadline: Date?)
}

public struct HoldRecord: Codable, Equatable, Sendable {
    public var pid: Int32
    public var label: String
    public var startedAt: Date

    public init(pid: Int32, label: String, startedAt: Date) {
        self.pid = pid
        self.label = label
        self.startedAt = startedAt
    }

    public static let maxLabelLength = 60

    public static func label(for arguments: [String]) -> String {
        let joined = arguments.joined(separator: " ")
        let cleaned = String(String.UnicodeScalarView(joined.unicodeScalars.map {
            CharacterSet.controlCharacters.contains($0) ? " " : $0
        }))
        let words = cleaned.split(separator: " ", omittingEmptySubsequences: true)
        let line = words.joined(separator: " ")
        guard line.count > maxLabelLength else { return line }
        return String(line.prefix(maxLabelLength - 1)) + "…"
    }

    public static let terminalLabel = "Terminal"

    public static func processLabel(pid: Int32) -> String {
        "Process \(pid)"
    }

    public static let startTolerance: TimeInterval = 2

    public static func live(
        _ records: [HoldRecord],
        startTime: (Int32) -> Date? = ProcessStartTime.of
    ) -> [HoldRecord] {
        records.filter { record in
            guard let started = startTime(record.pid) else { return false }
            return started <= record.startedAt.addingTimeInterval(startTolerance)
        }
    }
}

public struct HoldResult: Codable, Equatable, Sendable {
    public var hold: HoldRecord
    public var endedAt: Date
    public var exitStatus: Int32

    public init(hold: HoldRecord, endedAt: Date, exitStatus: Int32) {
        self.hold = hold
        self.endedAt = endedAt
        self.exitStatus = exitStatus
    }
}

public enum ProcessStartTime {
    @Sendable
    public static func of(_ pid: Int32) -> Date? {
        guard pid > 0 else { return nil }
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0,
              size == MemoryLayout<kinfo_proc>.stride,
              info.kp_proc.p_pid == pid
        else { return nil }
        let start = info.kp_proc.p_un.__p_starttime
        return Date(timeIntervalSince1970: TimeInterval(start.tv_sec)
            + TimeInterval(start.tv_usec) / 1_000_000)
    }
}

public struct HoldStorage: Sendable {
    public let directory: URL

    public init(directory: URL = HoldStorage.holdsDirectory) {
        self.directory = directory
    }

    public static var holdsDirectory: URL {
        SessionStorage.applicationSupportDirectory
            .appendingPathComponent("holds", isDirectory: true)
    }

    private func url(for pid: Int32) -> URL {
        directory.appendingPathComponent("\(pid).json")
    }

    public func write(_ record: HoldRecord) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        try encoder.encode(record).write(to: url(for: record.pid), options: .atomic)
    }

    public func remove(pid: Int32) {
        try? FileManager.default.removeItem(at: url(for: pid))
    }

    public var resultsDirectory: URL {
        directory.deletingLastPathComponent()
            .appendingPathComponent("hold-results", isDirectory: true)
    }

    public func writeResult(_ result: HoldResult) throws {
        try FileManager.default.createDirectory(
            at: resultsDirectory, withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        try encoder.encode(result).write(
            to: resultsDirectory.appendingPathComponent("\(result.hold.pid).json"),
            options: .atomic
        )
    }

    public func loadResults() -> [HoldResult] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: resultsDirectory.path)) ?? []
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return names.filter { $0.hasSuffix(".json") }.compactMap { name in
            guard let data = FileManager.default.contents(
                atPath: resultsDirectory.appendingPathComponent(name).path
            ) else { return nil }
            return try? decoder.decode(HoldResult.self, from: data)
        }
        .sorted { $0.endedAt < $1.endedAt }
    }

    public func removeResult(_ result: HoldResult) {
        let url = resultsDirectory.appendingPathComponent("\(result.hold.pid).json")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let data = FileManager.default.contents(atPath: url.path),
              (try? decoder.decode(HoldResult.self, from: data)) == result
        else { return }
        try? FileManager.default.removeItem(at: url)
    }

    public func loadAll() -> [HoldRecord] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return names.filter { $0.hasSuffix(".json") }.compactMap { name in
            guard let data = FileManager.default.contents(
                atPath: directory.appendingPathComponent(name).path
            ) else { return nil }
            return try? decoder.decode(HoldRecord.self, from: data)
        }
        .sorted { $0.startedAt < $1.startedAt }
    }

    public func loadLive(
        startTime: (Int32) -> Date? = ProcessStartTime.of
    ) -> [HoldRecord] {
        let all = loadAll()
        let live = HoldRecord.live(all, startTime: startTime)
        for record in all where !live.contains(record) {
            remove(pid: record.pid)
        }
        return live
    }
}

public enum HoldWarning {
    public static func message(
        appRunning: Bool,
        paused: Bool,
        anyway: String = "Running your command anyway."
    ) -> String? {
        if !appRunning {
            return "letitbrew: Let It Brew isn't running, so your Mac may still sleep. \(anyway)"
        }
        if paused {
            return "letitbrew: Let It Brew is paused, so your Mac may still sleep. \(anyway)"
        }
        return nil
    }
}
