import Testing
@testable import LetItBrewAppCore

@Test func maskedPhoneTopicNeverShowsOrSpeaksTheTopic() {
    let topic = "apple-river-stone-0042"
    let display = PhoneTopicDisplay(topic: topic, isRevealed: false)
    #expect(display.text == "••••••••••••••••••••")
    #expect(display.spokenTopic == "Topic hidden")
    #expect(display.toggleLabel == "Show topic and QR code")
    #expect(display.androidNote == "On Android, reveal the QR code and scan it to open the topic in ntfy.")
}

@Test func maskedPhoneTopicHidesItsLength() {
    #expect(PhoneTopicDisplay(topic: "a", isRevealed: false).text
        == PhoneTopicDisplay(topic: "apple-river-stone-0042", isRevealed: false).text)
}

@Test func revealedPhoneTopicShowsAndSpeaksTheTopic() {
    let display = PhoneTopicDisplay(topic: "apple-river-stone-0042", isRevealed: true)
    #expect(display.text == "apple-river-stone-0042")
    #expect(display.spokenTopic == "Topic apple-river-stone-0042")
    #expect(display.toggleLabel == "Hide topic and QR code")
    #expect(display.androidNote == "On Android, scan to open the topic in ntfy.")
}
