import Testing
@testable import LetItBrewAppCore

@Test func previewShowsTheNeedsYouAlertWhenItIsOn() {
    let preview = AlertPolicy.preview(settings: AlertSettings(desktopAlerts: true))
    #expect(preview?.kind == .needsYou)
    #expect(preview?.title == "Claude Code needs you")
    #expect(preview?.body == "my-app · Waiting for your approval")
}

@Test func previewFallsToTheFinishedAlertWhenNeedsYouIsOff() {
    let preview = AlertPolicy.preview(settings: AlertSettings(desktopAlerts: true, needsYou: false))
    #expect(preview?.kind == .finished)
    #expect(preview?.title == "Claude Code finished")
    #expect(preview?.body == "my-app · Worked for 12 min")
}

@Test func previewFallsToTheBatteryOrHeatAlertNext() {
    let preview = AlertPolicy.preview(settings: AlertSettings(
        desktopAlerts: true, needsYou: false, finished: false
    ))
    #expect(preview?.kind == .stoppedForPower)
    #expect(preview?.title == "Your Mac stopped keeping awake")
    #expect(preview?.body == "Battery reached 20%.")
}

@Test func previewFallsToTheWiFiAlertLast() {
    let preview = AlertPolicy.preview(settings: AlertSettings(
        desktopAlerts: true, needsYou: false, finished: false, stoppedForPower: false, wifiDropped: true
    ))
    #expect(preview?.kind == .wifiDropped)
    #expect(preview?.title == "Wi-Fi dropped while your Mac was closed")
    #expect(preview?.body == "Agents may be stuck until it reconnects.")
}

@Test func previewIsEmptyWhenNoKindIsOn() {
    let preview = AlertPolicy.preview(settings: AlertSettings(
        desktopAlerts: true, needsYou: false, finished: false, stoppedForPower: false, wifiDropped: false
    ))
    #expect(preview == nil)
}

@Test func previewHonoursHiddenProjectNames() {
    let preview = AlertPolicy.preview(settings: AlertSettings(desktopAlerts: true, hideProjectNames: true))
    #expect(preview?.body == "Waiting for your approval")
}
