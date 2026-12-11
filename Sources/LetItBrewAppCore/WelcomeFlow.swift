public enum WelcomeStep: String, CaseIterable, Equatable, Sendable {
    case hello
    case lookAndPlacement
    case agents
    case closedLid
    case done

    public static let count = allCases.count

    public var number: Int { Self.allCases.firstIndex(of: self)! + 1 }

    public var next: WelcomeStep? {
        number < Self.count ? Self.allCases[number] : nil
    }

    public var previous: WelcomeStep? {
        number > 1 ? Self.allCases[number - 2] : nil
    }
}

public enum WelcomeDecision: Equatable, Sendable {
    case nothing
    case moveToApplications
    case show(WelcomeStep)
}

public enum WelcomeFlow {
    public static func decide(
        done: Bool,
        savedStep: String?,
        isLoginLaunch: Bool,
        runsFromApplications: Bool
    ) -> WelcomeDecision {
        if isLoginLaunch { return .nothing }
        if !runsFromApplications { return .moveToApplications }
        if done { return .nothing }
        return .show(savedStep.flatMap(WelcomeStep.init(rawValue:)) ?? .hello)
    }
}
