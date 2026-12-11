import Testing
@testable import LetItBrewAppCore

@Test func commandAndPreviewModesNeverConstructOrdinaryScenes() {
    let cases: [(String, LetItBrewLaunchMode)] = [
        ("--register-daemon", .registerDaemon),
        ("--unregister-daemon", .unregisterDaemon),
        ("--probe-daemon", .probeDaemon),
        ("--prepare-update", .prepareUpdate),
        ("--prepare-daemon-upgrade", .prepareDaemonUpgrade),
        ("--hold-daemon", .holdDaemon),
        ("--probe-lid-display", .probeLidDisplay),
        ("--design-preview", .designPreview),
        ("--design-preview-settings", .designPreviewSettings),
        ("--design-preview-welcome", .designPreviewWelcome),
        ("--design-preview-notch", .designPreviewNotch),
        ("--design-preview-icons", .designPreviewIcons),
    ]

    for (argument, expected) in cases {
        let mode = LetItBrewLaunchMode(
            arguments: ["Snoozy", argument],
            allowsDesignPreview: true
        )

        #expect(mode == expected)
        #expect(!mode.constructsOrdinaryScenes)
    }
}

@Test func anOrdinaryLaunchConstructsTheOnlyMenuBarScene() {
    let mode = LetItBrewLaunchMode(
        arguments: ["Snoozy"],
        allowsDesignPreview: true
    )

    #expect(mode == .ordinary)
    #expect(mode.constructsOrdinaryScenes)
}

@Test func releaseBuildsDoNotRecognizeTheDebugDesignPreviewFlag() {
    let mode = LetItBrewLaunchMode(
        arguments: ["Snoozy", "--design-preview"],
        allowsDesignPreview: false
    )

    #expect(mode == .ordinary)
    #expect(mode.constructsOrdinaryScenes)
}

@Test func releaseBuildsDoNotRecognizeTheSettingsPreviewFlag() {
    let mode = LetItBrewLaunchMode(
        arguments: ["Snoozy", "--design-preview-settings"],
        allowsDesignPreview: false
    )

    #expect(mode == .ordinary)
    #expect(mode.constructsOrdinaryScenes)
}

@Test(arguments: ["--design-preview-welcome", "--design-preview-notch", "--design-preview-icons"])
func releaseBuildsDoNotRecognizeTheNewPreviewFlags(flag: String) {
    let mode = LetItBrewLaunchMode(
        arguments: ["Snoozy", flag],
        allowsDesignPreview: false
    )

    #expect(mode == .ordinary)
}

@Test func aDiagnosticCommandWinsOverUnrelatedArguments() {
    let mode = LetItBrewLaunchMode(
        arguments: ["Snoozy", "--unknown", "--probe-daemon"],
        allowsDesignPreview: true
    )

    #expect(mode == .probeDaemon)
    #expect(!mode.constructsOrdinaryScenes)
}

@Test func aReleaseCopyOutsideApplicationsOnlyAsksToBeMoved() {
    let mode = LetItBrewLaunchMode(
        arguments: ["Snoozy"],
        allowsDesignPreview: false,
        runsFromApplications: false,
        requiresApplications: true
    )

    #expect(mode == .moveToApplications)
    #expect(!mode.constructsOrdinaryScenes)
}

@Test func aReleaseCopyInApplicationsStartsNormally() {
    let mode = LetItBrewLaunchMode(
        arguments: ["Snoozy"],
        allowsDesignPreview: false,
        runsFromApplications: true,
        requiresApplications: true
    )

    #expect(mode == .ordinary)
}

@Test func aDebugBuildOutsideApplicationsStillStartsForLocalDevelopment() {
    let mode = LetItBrewLaunchMode(
        arguments: ["Snoozy"],
        allowsDesignPreview: true,
        runsFromApplications: false,
        requiresApplications: false
    )

    #expect(mode == .ordinary)
}

@Test func commandModesRunFromWhereverTheAppIs() {
    let mode = LetItBrewLaunchMode(
        arguments: ["Snoozy", "--probe-daemon"],
        allowsDesignPreview: false,
        runsFromApplications: false,
        requiresApplications: true
    )

    #expect(mode == .probeDaemon)
}
