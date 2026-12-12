extension LoginItemsWording {
    public func welcomeSteps(opened: Bool) -> [String] {
        [
            opened ? openedPane : String(localized: "Click Open Login Items below."),
            turnOnStep + "\n" + authenticationHint,
            String(localized: "Return here. Snoozy will detect the change."),
        ]
    }
}
