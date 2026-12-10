import Foundation

public enum PMSet {
    public static func parseSleepDisabled(from output: String?) -> Bool? {
        guard let output else { return nil }
        var found: Bool?
        for line in output.split(separator: "\n") {
            let fields = line.split(whereSeparator: \.isWhitespace)
            guard fields.count >= 2, fields[0] == "SleepDisabled" else { continue }
            let value: Bool
            switch fields[1] {
            case "0": value = false
            case "1": value = true
            default: return nil
            }
            if let found, found != value { return nil }
            found = value
        }
        return found ?? false
    }
}

public enum PowerModeSource: String, Codable, CaseIterable, Sendable {
    case battery
    case charger

    public static func mask(_ sources: Set<PowerModeSource>) -> Int {
        sources.reduce(0) { $0 | $1.maskBit }
    }

    public static func sources(fromMask mask: Int) -> Set<PowerModeSource> {
        guard mask >= 0 else { return [] }
        return Set(allCases.filter { mask & $0.maskBit != 0 })
    }

    private var maskBit: Int {
        switch self {
        case .battery: 1
        case .charger: 2
        }
    }

    public var pmsetFlag: String {
        switch self {
        case .battery: "-b"
        case .charger: "-c"
        }
    }
}

public struct PowerModeValue: Codable, Equatable, Sendable {
    public static let lowPower = 1

    public let key: String
    public let value: Int

    public init(key: String, value: Int) {
        self.key = key
        self.value = value
    }
}

public struct PowerModeSnapshot: Codable, Equatable, Sendable {
    public var battery: PowerModeValue?
    public var charger: PowerModeValue?

    public init(battery: PowerModeValue? = nil, charger: PowerModeValue? = nil) {
        self.battery = battery
        self.charger = charger
    }

    public subscript(source: PowerModeSource) -> PowerModeValue? {
        get {
            switch source {
            case .battery: battery
            case .charger: charger
            }
        }
        set {
            switch source {
            case .battery: battery = newValue
            case .charger: charger = newValue
            }
        }
    }

    public var sources: [PowerModeSource] {
        PowerModeSource.allCases.filter { self[$0] != nil }
    }

    public var isLowPowerEverywhere: Bool {
        !sources.isEmpty && sources.allSatisfy { self[$0]?.value == PowerModeValue.lowPower }
    }
}

extension PMSet {
    public static let powerModeKeys: Set<String> = ["powermode", "lowpowermode"]

    public static func parsePowerModes(from output: String?) -> PowerModeSnapshot? {
        guard let output, !output.isEmpty else { return nil }
        var snapshot = PowerModeSnapshot()
        var section: PowerModeSource?
        for line in output.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasSuffix(":"), !line.hasPrefix(" ") {
                section = switch trimmed {
                case "Battery Power:": .battery
                case "AC Power:": .charger
                default: nil
                }
                continue
            }
            guard let section else { continue }
            let fields = trimmed.split(whereSeparator: \.isWhitespace)
            guard fields.count == 2, powerModeKeys.contains(String(fields[0])) else { continue }
            guard let value = Int(fields[1]), value >= 0 else { return nil }
            let reading = PowerModeValue(key: String(fields[0]), value: value)
            if let existing = snapshot[section], existing != reading { return nil }
            snapshot[section] = reading
        }
        return snapshot
    }
}
