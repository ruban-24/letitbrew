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
    #expect(preview.body == "snoozy · Finished after 12 min")
}

@Test func previewFallsToTheBatteryOrHeatAlertNext() {
    let preview = AlertPolicy.preview(settings: AlertSettings(
        desktopAlerts: true, needsYou: false, finished: false
    ))
    #expect(preview.title == "Your Mac can sleep")
    #expect(preview.body == "Battery reached 20%")
}

@Test func previewFallsToTheWiFiAlertLast() {
    let preview = AlertPolicy.preview(settings: AlertSettings(
        desktopAlerts: true, needsYou: false, finished: false, stoppedForPower: false, wifiDropped: true
    ))
    #expect(preview.title == "Wi-Fi dropped while the lid was closed")
    #expect(preview.body == "Your agents can resume when Wi-Fi returns.")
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
    #expect(finished.body == "Finished after 12 min")
}
