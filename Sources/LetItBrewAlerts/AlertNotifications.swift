import Foundation
internal import UserNotifications

@frozen
public enum AlertNotificationAuthorization: Sendable, Equatable {
    case notDetermined
    case allowed
    case denied
}

@MainActor
public final class AlertNotifications {
    public static let shared = AlertNotifications()

    fileprivate nonisolated static let agentPIDKey = "agentPID"
    private var center: UNUserNotificationCenter { .current() }
    private var delegate: ClickDelegate?

    private init() {}

    public func install(onClick: @escaping @MainActor (Int32) -> Void) {
        let delegate = ClickDelegate(onClick: onClick)
        self.delegate = delegate
        center.delegate = delegate
    }

    public func post(identifier: String, title: String, body: String, agentPID: Int32?) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if let agentPID {
            content.userInfo = [Self.agentPIDKey: Int(agentPID)]
        }
        center.add(UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: nil
        ))
    }

    public func requestAuthorization() async -> AlertNotificationAuthorization {
        _ = try? await center.requestAuthorization(options: [.alert])
        return await authorization()
    }

    public func authorization() async -> AlertNotificationAuthorization {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notDetermined
        case .denied: .denied
        default: .allowed
        }
    }
}

private final class ClickDelegate: NSObject, UNUserNotificationCenterDelegate, Sendable {
    private let onClick: @MainActor (Int32) -> Void

    init(onClick: @escaping @MainActor (Int32) -> Void) {
        self.onClick = onClick
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier,
              let pid = response.notification.request.content.userInfo[AlertNotifications.agentPIDKey] as? Int
        else { return }
        let agentPID = Int32(pid)
        await MainActor.run {
            onClick(agentPID)
        }
    }
}
