public struct PhoneTopicDisplay: Equatable, Sendable {
    public let text: String
    public let spokenTopic: String
    public let toggleLabel: String
    public let androidNote: String

    public init(topic: String, isRevealed: Bool) {
        if isRevealed {
            text = topic
            spokenTopic = "Topic \(topic)"
            toggleLabel = "Hide topic and QR code"
            androidNote = "On Android, scan to open the topic in ntfy."
        } else {
            text = String(repeating: "•", count: 20)
            spokenTopic = "Topic hidden"
            toggleLabel = "Show topic and QR code"
            androidNote = "On Android, reveal the QR code and scan it to open the topic in ntfy."
        }
    }
}
