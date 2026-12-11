public enum LetItBrewLaunchMode: String, CaseIterable, Equatable, Sendable {
    case ordinary
    case registerDaemon
    case unregisterDaemon
    case probeDaemon
    case prepareUpdate
    case prepareDaemonUpgrade
    case holdDaemon
    case probeLidDisplay
    case designPreview
    case designPreviewSettings
    case designPreviewWelcome
    case designPreviewNotch
    case designPreviewIcons
    case moveToApplications

    public init(
        arguments: [String],
        allowsDesignPreview: Bool,
        runsFromApplications: Bool = true,
        requiresApplications: Bool = false
    ) {
        if arguments.contains("--register-daemon") {
            self = .registerDaemon
        } else if arguments.contains("--unregister-daemon") {
            self = .unregisterDaemon
        } else if arguments.contains("--probe-daemon") {
            self = .probeDaemon
        } else if arguments.contains("--prepare-update") {
            self = .prepareUpdate
        } else if arguments.contains("--prepare-daemon-upgrade") {
            self = .prepareDaemonUpgrade
        } else if arguments.contains("--hold-daemon") {
            self = .holdDaemon
        } else if arguments.contains("--probe-lid-display") {
            self = .probeLidDisplay
        } else if allowsDesignPreview,
                  arguments.contains("--design-preview-settings") {
            self = .designPreviewSettings
        } else if allowsDesignPreview,
                  arguments.contains("--design-preview-welcome") {
            self = .designPreviewWelcome
        } else if allowsDesignPreview,
                  arguments.contains("--design-preview-notch") {
            self = .designPreviewNotch
        } else if allowsDesignPreview,
                  arguments.contains("--design-preview-icons") {
            self = .designPreviewIcons
        } else if allowsDesignPreview,
                  arguments.contains("--design-preview") {
            self = .designPreview
        } else if requiresApplications, !runsFromApplications {
            self = .moveToApplications
        } else {
            self = .ordinary
        }
    }

    public var constructsOrdinaryScenes: Bool {
        self == .ordinary
    }
}
