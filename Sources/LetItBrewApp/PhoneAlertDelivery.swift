import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import LetItBrewAppCore
import Security

@MainActor
final class PhoneAlerts: ObservableObject {
    enum TestState: Equatable {
        case idle
        case sending
        case failed
    }

    @Published private(set) var topic: String?
    @Published private(set) var server: URL
    @Published private(set) var token: String?
    @Published private(set) var testSentAt: Date?
    @Published private(set) var testState: TestState = .idle
    @Published private(set) var isOn: Bool
    @Published private(set) var hasSentTest: Bool
    @Published var alwaysSendToPhone: Bool {
        didSet { defaults.set(alwaysSendToPhone, forKey: Keys.alwaysSendToPhone) }
    }

    private enum Keys {
        static let topic = "ntfyTopic"
        static let server = "ntfyServer"
        static let testSentAt = "ntfyTestSentAt"
        static let alwaysSendToPhone = "alwaysSendToPhone"
        static let isOn = "phoneAlertsOn"
        static let hasSentTest = "ntfyTestSent"
    }

    private let defaults: UserDefaults
    private let keychain: NtfyTokenKeychain

    init(defaults: UserDefaults, keychain: NtfyTokenKeychain = NtfyTokenKeychain()) {
        self.defaults = defaults
        self.keychain = keychain
        topic = defaults.string(forKey: Keys.topic)
        server = defaults.string(forKey: Keys.server).flatMap(NtfyServer.parse)
            ?? NtfyServer.default
        testSentAt = defaults.object(forKey: Keys.testSentAt) as? Date
        alwaysSendToPhone = defaults.bool(forKey: Keys.alwaysSendToPhone)
        isOn = defaults.bool(forKey: Keys.isOn)
        hasSentTest = defaults.bool(forKey: Keys.hasSentTest)
        token = topic == nil ? nil : keychain.read()
    }

    var isWorking: Bool { isOn && topic != nil && testSentAt != nil }

    var configuration: NtfyConfiguration? {
        topic.map { NtfyConfiguration(server: server, topic: $0, token: token) }
    }

    func setUp() {
        var generator = SystemRandomNumberGenerator()
        let resolved = NtfyTopic.resolve(existing: topic, using: &generator)
        if resolved != topic {
            topic = resolved
            defaults.set(resolved, forKey: Keys.topic)
            setTestSent(nil)
        }
        setOn(true)
    }

    func turnOff() {
        setOn(false)
    }

    func cancel() {
        turnOff()
        guard !hasSentTest else { return }
        topic = nil
        defaults.removeObject(forKey: Keys.topic)
        server = NtfyServer.default
        defaults.removeObject(forKey: Keys.server)
        token = nil
        keychain.delete()
        alwaysSendToPhone = false
        setTestSent(nil)
    }

    @discardableResult
    func setServer(_ text: String) -> Bool {
        var access = NtfyServerAccess(server: server, token: token)
        guard access.setServer(text) else { return false }
        guard access.server != server else { return true }
        server = access.server
        defaults.set(access.server.absoluteString, forKey: Keys.server)
        if access.token != token {
            token = access.token
            keychain.delete()
        }
        setTestSent(nil)
        return true
    }

    func setToken(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let newToken = trimmed.isEmpty ? nil : trimmed
        guard newToken != token else { return }
        token = newToken
        if let newToken { keychain.save(newToken) } else { keychain.delete() }
        setTestSent(nil)
    }

    func sendTest() {
        guard let configuration, testState != .sending else { return }
        testState = .sending
        Task { [weak self] in
            let sent = await Self.publisher(configuration).publish(
                title: NtfyPublisher.testTitle,
                body: NtfyPublisher.testBody
            )
            guard let self else { return }
            let current = self.configuration == configuration
            self.testState = sent || !current ? .idle : .failed
            if sent, current { self.setTestSent(Date()) }
        }
    }

    func deliver(_ alerts: [Alert]) -> Task<Void, Never>? {
        guard isWorking, let configuration else { return nil }
        let messages = alerts
            .filter { $0.destinations.contains(.phone) }
            .map { (title: $0.title, body: $0.body) }
        guard !messages.isEmpty else { return nil }
        let publisher = Self.publisher(configuration)
        return Task.detached {
            await withTaskGroup(of: Void.self) { group in
                for message in messages {
                    group.addTask {
                        await publisher.publish(title: message.title, body: message.body)
                    }
                }
            }
        }
    }

    private static func publisher(_ configuration: NtfyConfiguration) -> NtfyPublisher {
        NtfyPublisher(configuration: configuration, transport: urlSession)
    }

    private static let urlSession: NtfyTransport = { request in
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 15
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        let (_, response) = try await session.data(for: request)
        return (response as? HTTPURLResponse)?.statusCode ?? 0
    }

    private func setOn(_ on: Bool) {
        isOn = on
        defaults.set(on, forKey: Keys.isOn)
    }

    private func setTestSent(_ date: Date?) {
        testSentAt = date
        defaults.set(date, forKey: Keys.testSentAt)
        if date != nil, !hasSentTest {
            hasSentTest = true
            defaults.set(true, forKey: Keys.hasSentTest)
        }
        if date == nil, testState == .failed { testState = .idle }
    }
}

struct NtfyTokenKeychain {
    private let service = (Bundle.main.bundleIdentifier ?? "com.ruban24.letitbrew") + ".ntfy"
    private let account = "access-token"

    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    func read() -> String? {
        var query = query
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data
        else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func save(_ token: String) {
        delete()
        var item = query
        item[kSecValueData as String] = Data(token.utf8)
        item[kSecAttrLabel as String] = "Let It Brew ntfy access token"
        SecItemAdd(item as CFDictionary, nil)
    }

    func delete() {
        SecItemDelete(query as CFDictionary)
    }
}

enum NtfyQRCode {
    static func image(for url: URL) -> NSImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(url.absoluteString.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        let representation = NSCIImageRep(ciImage: scaled)
        let image = NSImage(size: representation.size)
        image.addRepresentation(representation)
        return image
    }
}
