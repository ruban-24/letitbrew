import Foundation

public struct NtfyConfiguration: Equatable, Sendable {
    public var server: URL
    public var topic: String
    public var token: String?

    public init(server: URL, topic: String, token: String?) {
        self.server = server
        self.topic = topic
        self.token = token
    }

    public var androidSubscribeLink: URL {
        URL(string: "ntfy://\(NtfyServer.displayHost(server))/\(topic)")!
    }
}

public enum NtfyTopic {
    public static func generate() -> String {
        var generator = SystemRandomNumberGenerator()
        return generate(using: &generator)
    }

    public static func resolve<G: RandomNumberGenerator>(existing: String?, using generator: inout G) -> String {
        existing ?? generate(using: &generator)
    }

    public static func generate<G: RandomNumberGenerator>(using generator: inout G) -> String {
        let words = (0..<3).map { _ in
            BIP39EnglishWords.all[Int.random(in: 0..<BIP39EnglishWords.all.count, using: &generator)]
        }
        let number = Int.random(in: 0..<10_000, using: &generator)
        return (words + [String(format: "%04d", number)]).joined(separator: "-")
    }
}

public enum NtfyServer {
    public static let `default` = URL(string: "https://ntfy.sh")!

    public static func parse(_ text: String) -> URL? {
        var trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") { trimmed.removeLast() }
        guard let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty,
              components.query == nil, components.fragment == nil,
              components.user == nil, components.password == nil
        else { return nil }
        return components.url
    }

    public static func displayHost(_ server: URL) -> String {
        var text = server.host ?? server.absoluteString
        if let port = server.port { text += ":\(port)" }
        let path = server.path
        if !path.isEmpty, path != "/" { text += path }
        return text
    }
}

public struct NtfyServerAccess: Equatable, Sendable {
    public private(set) var server: URL
    public private(set) var token: String?

    public init(server: URL, token: String?) {
        self.server = server
        self.token = token
    }

    public mutating func setServer(_ text: String) -> Bool {
        guard let url = NtfyServer.parse(text) else { return false }
        guard url != server else { return true }
        server = url
        token = nil
        return true
    }
}

public typealias NtfyTransport = @Sendable (URLRequest) async throws -> Int

public struct NtfyPublisher: Sendable {
    public static let testTitle = "Let It Brew test"
    public static let testBody = "Phone alerts are working."

    let configuration: NtfyConfiguration
    let transport: NtfyTransport
    let retryDelay: TimeInterval

    public init(
        configuration: NtfyConfiguration,
        transport: @escaping NtfyTransport,
        retryDelay: TimeInterval = 2
    ) {
        self.configuration = configuration
        self.transport = transport
        self.retryDelay = retryDelay
    }

    @discardableResult
    public func publish(title: String, body: String) async -> Bool {
        let request = request(title: title, body: body)
        if await attempt(request) { return true }
        if retryDelay > 0 {
            try? await Task.sleep(nanoseconds: UInt64(retryDelay * 1_000_000_000))
        }
        return await attempt(request)
    }

    private func attempt(_ request: URLRequest) async -> Bool {
        guard let status = try? await transport(request) else { return false }
        return (200..<300).contains(status)
    }

    private func request(title: String, body: String) -> URLRequest {
        var request = URLRequest(url: configuration.server.appendingPathComponent(""))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = configuration.token, !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try? JSONSerialization.data(withJSONObject: [
            "topic": configuration.topic,
            "title": title,
            "message": body,
        ])
        return request
    }
}
