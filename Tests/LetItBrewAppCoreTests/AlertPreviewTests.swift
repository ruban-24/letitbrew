import Testing
@testable import LetItBrewAppCore

@Test func previewShowsTheNeedsYouAlertWhenItIsOn() {
    let preview = AlertPolicy.preview(settings: AlertSettings(desktopAlerts: true))
    #expect(preview.title == "Claude Code needs you")
    #expect(preview.body == "snoozy · Waiting for your approval")
}

@Test func previewFallsToTheFinishedAlertWhenNeedsYouIsOff() {
    let preview = AlertPolicy.preview(settings: AlertSettings(desktopAlerts: true, needsYou: false))
    #expect(preview.title == "Claude Code finished")
    #expect(preview.body == "snoozy · Worked for 12 min")
}

@Test func previewFallsToTheBatteryOrHeatAlertNext() {
    let preview = AlertPolicy.preview(settings: AlertSettings(
        desktopAlerts: true, needsYou: false, finished: false
    ))
    #expect(preview.title == "Your Mac stopped keeping awake")
    #expect(preview.body == "Battery reached 20%.")
}

@Test func previewFallsToTheWiFiAlertLast() {
    let preview = AlertPolicy.preview(settings: AlertSettings(
        desktopAlerts: true, needsYou: false, finished: false, stoppedForPower: false, wifiDropped: true
    ))
    #expect(preview.title == "Wi-Fi dropped while your Mac was closed")
    #expect(preview.body == "Agents may be stuck until it reconnects.")
}

@Test func previewAsksForAChoiceWhenNoKindIsOn() {
    let preview = AlertPolicy.preview(settings: AlertSettings(
        desktopAlerts: true, needsYou: false, finished: false, stoppedForPower: false, wifiDropped: false
    ))
    #expect(preview.title == "No alerts chosen")
    #expect(preview.body == "Choose an alert below.")
}

@Test func previewSaysAlertsAreOffWithoutAChannel() {
    let preview = AlertPolicy.preview(settings: AlertSettings(desktopAlerts: false, phoneAlerts: false))
    #expect(preview.title == "Alerts are off")
    #expect(preview.body == "Turn on desktop or phone alerts.")
}

@Test func previewShowsAnAlertWhenOnlyThePhoneIsOn() {
    let preview = AlertPolicy.preview(settings: AlertSettings(desktopAlerts: false, phoneAlerts: true))
    #expect(preview.title == "Claude Code needs you")
}

@Test func previewHonoursHiddenProjectNames() {
    let waiting = AlertPolicy.preview(settings: AlertSettings(desktopAlerts: true, hideProjectNames: true))
    #expect(waiting.body == "Waiting for your approval")

    let finished = AlertPolicy.preview(settings: AlertSettings(
        desktopAlerts: true, needsYou: false, hideProjectNames: true
    ))
    #expect(finished.body == "Worked for 12 min")
}
