import Foundation
import Testing
@testable import LetItBrewAppCore

private actor StubServer {
    enum Outcome {
        case status(Int)
        case failure(URLError.Code)
    }

    private var outcomes: [Outcome]
    private(set) var requests: [URLRequest] = []

    init(_ outcomes: [Outcome]) {
        self.outcomes = outcomes
    }

    func handle(_ request: URLRequest) throws -> Int {
        requests.append(request)
        let outcome = outcomes.isEmpty ? .status(200) : outcomes.removeFirst()
        switch outcome {
        case .status(let code): return code
        case .failure(let code): throw URLError(code)
        }
    }

    var transport: NtfyTransport {
        { request in try await self.handle(request) }
    }
}

private let configuration = NtfyConfiguration(
    server: URL(string: "https://ntfy.example.com")!,
    topic: "letitbrew-abcdefghjkmnpqrs",
    token: nil
)

private func publish(
    _ outcomes: [StubServer.Outcome],
    configuration: NtfyConfiguration = configuration
) async -> (sent: Bool, requests: [URLRequest]) {
    let server = StubServer(outcomes)
    let publisher = NtfyPublisher(
        configuration: configuration,
        transport: await server.transport,
        retryDelay: 0
    )
    let sent = await publisher.publish(
        title: "Claude Code needs you · letitbrew",
        body: "Waiting for your approval"
    )
    return (sent, await server.requests)
}

private func json(_ request: URLRequest) -> [String: String] {
    let object = try? JSONSerialization.jsonObject(with: request.httpBody ?? Data())
    return object as? [String: String] ?? [:]
}

@Test func publishIsOneJSONPostToTheServerRoot() async throws {
    let (sent, requests) = await publish([.status(200)])
    #expect(sent)
    let request = try #require(requests.only)
    #expect(request.httpMethod == "POST")
    #expect(request.url?.absoluteString == "https://ntfy.example.com/")
    #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
    #expect(json(request) == [
        "topic": "letitbrew-abcdefghjkmnpqrs",
        "title": "Claude Code needs you · letitbrew",
        "message": "Waiting for your approval",
    ])
}

@Test func anAccessTokenIsSentAsABearerTokenAndOnlyWhenSet() async throws {
    let plain = try #require(await publish([.status(200)]).requests.only)
    #expect(plain.value(forHTTPHeaderField: "Authorization") == nil)

    var withToken = configuration
    withToken.token = "tk_secret"
    let authorized = try #require(
        await publish([.status(200)], configuration: withToken).requests.only
    )
    #expect(authorized.value(forHTTPHeaderField: "Authorization") == "Bearer tk_secret")
}

@Test func aFailedSendRetriesOnceThenDrops() async {
    let timedOut = await publish([.failure(.timedOut), .failure(.timedOut), .status(200)])
    #expect(!timedOut.sent)
    #expect(timedOut.requests.count == 2)

    let rejected = await publish([.status(500), .status(403)])
    #expect(!rejected.sent)
    #expect(rejected.requests.count == 2)
}

@Test func aRetryThatSucceedsCountsAsSent() async {
    let result = await publish([.failure(.networkConnectionLost), .status(200)])
    #expect(result.sent)
    #expect(result.requests.count == 2)
}

@Test func aSuccessfulSendIsNeverRepeated() async {
    let result = await publish([.status(201)])
    #expect(result.sent)
    #expect(result.requests.count == 1)
}

private struct ConstantRandom: RandomNumberGenerator {
    let value: UInt64

    mutating func next() -> UInt64 { value }
}

@Test func newTopicsAreThreeEasyWordsAndFourDigits() {
    var lowest = ConstantRandom(value: 1)
    #expect(NtfyTopic.generate(using: &lowest) == "abandon-abandon-abandon-0000")
    var highest = ConstantRandom(value: .max)
    #expect(NtfyTopic.generate(using: &highest) == "zoo-zoo-zoo-9999")

    var system = SystemRandomNumberGenerator()
    let topic = NtfyTopic.generate(using: &system)
    let parts = topic.split(separator: "-").map(String.init)
    #expect(parts.count == 4)
    #expect(parts.prefix(3).allSatisfy(BIP39EnglishWords.all.contains))
    #expect(parts[3].count == 4)
    #expect(parts[3].allSatisfy { ("0"..."9").contains($0) })
    #expect(NtfyTopic.generate(using: &system) != topic)
}

@Test func topicsUseTheWholeBIP39EnglishList() {
    #expect(BIP39EnglishWords.all.count == 2048)
    #expect(Set(BIP39EnglishWords.all).count == 2048)
    #expect(BIP39EnglishWords.all.first == "abandon")
    #expect(BIP39EnglishWords.all.last == "zoo")
}

@Test func settingUpAgainKeepsAnExistingTopic() {
    var generator = ConstantRandom(value: 1)
    #expect(NtfyTopic.resolve(existing: "letitbrew-abcdefghjkmnpqrs", using: &generator) == "letitbrew-abcdefghjkmnpqrs")
    #expect(NtfyTopic.resolve(existing: "maple-otter-quiet-4821", using: &generator) == "maple-otter-quiet-4821")
    #expect(NtfyTopic.resolve(existing: nil, using: &generator) == "abandon-abandon-abandon-0000")
}

@Test func serverMustBeHTTPSSoTheTokenNeverTravelsInTheClear() {
    #expect(NtfyServer.parse("https://ntfy.sh")?.absoluteString == "https://ntfy.sh")
    #expect(NtfyServer.parse("  https://push.example.com/ ")?.absoluteString == "https://push.example.com")
    #expect(NtfyServer.parse("https://example.com/ntfy/")?.absoluteString == "https://example.com/ntfy")
    #expect(NtfyServer.parse("http://push.example.com") == nil)
    #expect(NtfyServer.parse("push.example.com") == nil)
    #expect(NtfyServer.parse("https://") == nil)
    #expect(NtfyServer.parse("") == nil)
}

@Test func publishingToAServerUnderAPathPostsToThatRoot() async throws {
    var custom = configuration
    custom.server = try #require(NtfyServer.parse("https://example.com/ntfy"))
    let request = try #require(await publish([.status(200)], configuration: custom).requests.only)
    #expect(request.url?.absoluteString == "https://example.com/ntfy/")
}

@Test func theAndroidLinkOpensTheTopicOnTheRealServer() {
    #expect(configuration.androidSubscribeLink.absoluteString == "ntfy://ntfy.example.com/letitbrew-abcdefghjkmnpqrs")
    let selfHosted = NtfyConfiguration(
        server: URL(string: "https://example.com:8443/ntfy")!,
        topic: "maple-otter-quiet-4821",
        token: nil
    )
    #expect(selfHosted.androidSubscribeLink.absoluteString == "ntfy://example.com:8443/ntfy/maple-otter-quiet-4821")
    #expect(NtfyServer.displayHost(URL(string: "https://ntfy.sh")!) == "ntfy.sh")
    #expect(NtfyServer.displayHost(URL(string: "https://example.com:8443/ntfy")!) == "example.com:8443/ntfy")
}

private extension Array {
    var only: Element? { count == 1 ? first : nil }
}

@Test func changingTheServerDropsTheTokenItWasFor() {
    var access = NtfyServerAccess(
        server: URL(string: "https://ntfy.example.com")!,
        token: "tk_private"
    )
    let accepted = access.setServer("https://ntfy.sh")
    #expect(accepted)
    #expect(access == NtfyServerAccess(server: URL(string: "https://ntfy.sh")!, token: nil))
}

@Test func settingTheSameServerKeepsTheToken() {
    var access = NtfyServerAccess(
        server: URL(string: "https://ntfy.example.com")!,
        token: "tk_private"
    )
    let accepted = access.setServer(" https://ntfy.example.com/ ")
    #expect(accepted)
    #expect(access.token == "tk_private")
}

@Test func anInvalidServerChangesNothing() {
    let original = NtfyServerAccess(
        server: URL(string: "https://ntfy.example.com")!,
        token: "tk_private"
    )
    var access = original
    let accepted = access.setServer("http://ntfy.sh")
    #expect(!accepted)
    #expect(access == original)
}

@Test func theTestAlertSaysSnoozy() {
    #expect(NtfyPublisher.testTitle == "Snoozy test")
    #expect(NtfyPublisher.testBody == "Phone alerts are working.")
}
