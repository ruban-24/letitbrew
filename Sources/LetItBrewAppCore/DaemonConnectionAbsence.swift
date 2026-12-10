import Foundation

public enum DaemonConnectionAbsence: Equatable, Sendable {
    case affirmativelyAbsent
    case mustBlock
}

public enum DaemonConnectionAbsenceClassifier {
    public static func classify(domain: String, code: Int) -> DaemonConnectionAbsence {
        guard domain == NSCocoaErrorDomain, code == NSXPCConnectionInvalid else {
            return .mustBlock
        }
        return .affirmativelyAbsent
    }
}
