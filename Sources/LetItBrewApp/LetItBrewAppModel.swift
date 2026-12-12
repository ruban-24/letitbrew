import AppKit
import Combine
import Foundation
import os
import LetItBrewAppCore
import LetItBrewCore

enum LetItBrewPresentationState: String {
    case awake = "AWAKE"
    case idle = "IDLE"
    case paused = "PAUSED"
}

struct LetItBrewSnapshot: Sendable {
    let sessions: [SessionRecord]
    let holds: [HoldRecord]
    var holdResults: [HoldResult] = []
    var hiddenSessionIDs: Set<String> = []
    let power: PowerState
    let clamshell: ClamshellStateReading
    let displays: ActiveDisplayTopologyReading
    let agentChildren: [AgentChildProcess]
    let now: Date
}

struct AgentHookHealth: Identifiable, Equatable, Sendable {
    typealias State = AgentConnectionState

    let id: String
    let name: String
    let state: State
    let details: [String]
    let disposition: AgentConnectionDisposition

    init(
        id: String,
        name: String,
        state: State,
        details: [String],
        disposition: AgentConnectionDisposition = .managed
    ) {
        self.id = id
        self.name = name
        self.state = state
        self.details = details
        self.disposition = disposition
    }
}

private struct HelperRunResult: Sendable {
    let status: Int32
    let output: String
    let timedOut: Bool
}

private struct ExactPreparationResult: Sendable {
    let helper: HelperRunResult
    let changedVendorBytes: Bool
    let inspection: DiskHookInspection
    let selectedTarget: URL?
    let finalInspection: AgentExactPreparation.Inspection
}

private enum DiskHookInspection: Sendable {
    case absent
    case healthy
    case needsConnection(details: [String])
    case invalid(details: [String])
}

private struct ExactTargetSelection {
    let recordedTarget: String?
    let firstConnectResolvedTarget: URL
}

private struct ExactDiskObservation {
    let core: AgentExactRefreshCoordinator.Observation
    let disk: DiskHookInspection
}

private struct AgentConnectionRefresh: Sendable {
    let health: [AgentHookHealth]
    let changedAgents: [String]
}

private struct InitialAgentLaunch: Sendable {
    let decision: AgentLaunchConnectionDecision
    let inspections: [AgentConnectionInspection]
}

private struct UserDefaultsLaunchAtLoginChoicePersistence: LaunchAtLoginChoicePersisting, @unchecked Sendable {
    let defaults: UserDefaults

    func loadChoice() -> Bool? {
        guard defaults.object(forKey: "launchAtLogin") != nil else { return nil }
        return defaults.bool(forKey: "launchAtLogin")
    }

    func saveChoice(_ enabled: Bool) {
        defaults.set(enabled, forKey: "launchAtLogin")
    }
}

private enum HoldSettingsPreferenceKey {
    static let pause = "snoozyPaused"
    static let closedLidEnabled = "keepWorkingWithLidClosed"
    static let migrationCompleted = "holdSettingsMigrationV1Completed"
    static let legacySystemMode = "keepAwakeMode"
    static let legacyClosedLidMode = "lidClosedMode"
}

private struct FileManualSessionPersistence: ManualSessionPersisting {
    let storage = ManualSessionStorage()

    func loadManualSession() -> ManualSessionRecord? { storage.load() }
    func saveManualSession(_ record: ManualSessionRecord?) { try? storage.save(record) }
}

private struct UserDefaultsLetItBrewPausePersistence: LetItBrewPausePersisting, @unchecked Sendable {
    let defaults: UserDefaults

    func loadPause() -> Bool {
        defaults.bool(forKey: HoldSettingsPreferenceKey.pause)
    }

    func savePause(_ isPaused: Bool) {
        defaults.set(isPaused, forKey: HoldSettingsPreferenceKey.pause)
    }
}

private final class UserDefaultsAutomaticUpdatePersistence:
    AutomaticUpdatePersisting,
    @unchecked Sendable
{
    private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults, key: String) {
        self.defaults = defaults
        self.key = key
    }

    func load() -> AutomaticUpdateSnapshot {
        guard let data = defaults.data(forKey: key),
              let snapshot = try? PropertyListDecoder().decode(
                  AutomaticUpdateSnapshot.self,
                  from: data
              )
        else {
            return AutomaticUpdateSnapshot(lastAttemptAt: nil, availableRelease: nil)
        }
        return snapshot
    }

    func save(_ snapshot: AutomaticUpdateSnapshot) {
        guard let data = try? PropertyListEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: key)
    }
}

private struct UserDefaultsLetItBrewSettingsMigrationPersistence:
    LetItBrewSettingsMigrationPersisting,
    @unchecked Sendable
{
    let defaults: UserDefaults

    func loadMigrationCompleted() -> Bool {
        defaults.bool(forKey: HoldSettingsPreferenceKey.migrationCompleted)
    }

    func loadExplicitPause() -> Bool? {
        optionalBool(forKey: HoldSettingsPreferenceKey.pause)
    }

    func loadExplicitClosedLidEnabled() -> Bool? {
        optionalBool(forKey: HoldSettingsPreferenceKey.closedLidEnabled)
    }

    func loadLegacySystemMode() -> String? {
        defaults.string(forKey: HoldSettingsPreferenceKey.legacySystemMode)
    }

    func loadLegacyClosedLidMode() -> String? {
        defaults.string(forKey: HoldSettingsPreferenceKey.legacyClosedLidMode)
    }

    func savePause(_ isPaused: Bool) {
        defaults.set(isPaused, forKey: HoldSettingsPreferenceKey.pause)
    }

    func saveClosedLidEnabled(_ isEnabled: Bool) {
        defaults.set(isEnabled, forKey: HoldSettingsPreferenceKey.closedLidEnabled)
    }

    func discardLegacyHoldModes() {
        defaults.removeObject(forKey: HoldSettingsPreferenceKey.legacySystemMode)
        defaults.removeObject(forKey: HoldSettingsPreferenceKey.legacyClosedLidMode)
    }

    func markMigrationCompleted() {
        defaults.set(true, forKey: HoldSettingsPreferenceKey.migrationCompleted)
    }

    private func optionalBool(forKey key: String) -> Bool? {
        guard defaults.object(forKey: key) != nil else { return nil }
        return defaults.bool(forKey: key)
    }
}

enum UpdateConfirmationSurface {
    case menuBar
    case settings
}

@MainActor
final class LetItBrewAppModel: ObservableObject {
    private static let logger = Logger(
        subsystem: "com.ruban24.snoozy",
        category: "lid-close-display"
    )
    @Published private(set) var sessions: [MenuSessionPresentation] = []
    @Published private(set) var hasLoadedSessionSnapshot = false
    @Published private(set) var sessionGroups: [MenuRepositoryPresentation] = []
    @Published private(set) var idleSessions: [MenuSessionPresentation] = []
    @Published private(set) var holdRows: [MenuHoldPresentation] = []
    @Published private(set) var presentationState: LetItBrewPresentationState = .idle
    @Published private(set) var reason = "Your Mac can sleep"
    @Published private(set) var mood: SnoozyMood = .asleep
    @Published private(set) var menuBarToolTip = "Watching for agents"
    @Published var look: SnoozyLook {
        didSet { look.save(to: defaults) }
    }
    @Published var snoozyHome: SnoozyHome {
        didSet {
            if !applyingHomeDefault { defaults.set(snoozyHome.rawValue, forKey: Keys.snoozyHome) }
        }
    }
    private var applyingHomeDefault = false
    @Published private(set) var builtInDisplay = BuiltInDisplayReading.none
    @Published private var lastKnownBuiltInNotch: Bool?
    @Published private(set) var daemonAvailable = false
    @Published var requestedSettingsPane: SettingsPane?
    @Published private(set) var daemonRecoveryState: DaemonRecoveryState = .checking
    @Published private(set) var daemonReconnectGrace = ClosedLidReconnectGrace()
    @Published private(set) var ownsHold = false
    @Published private(set) var awakeSince: Date?
    @Published private(set) var lastStretch: DateInterval?
    @Published private(set) var isPaused: Bool
    @Published private(set) var keepAwakeRow: MenuKeepAwakeRunningPresentation?
    @Published private(set) var manualSessionHeaderDetail: String?
    @Published var onlyWhileConnectedToPower: Bool {
        didSet {
            defaults.set(onlyWhileConnectedToPower, forKey: Keys.onlyWhileConnectedToPower)
            refreshNow()
        }
    }
    @Published var respectLowPowerMode: Bool {
        didSet {
            defaults.set(respectLowPowerMode, forKey: Keys.respectLowPowerMode)
            refreshNow()
        }
    }
    @Published var allowDisplaysToSleep: Bool {
        didSet {
            defaults.set(allowDisplaysToSleep, forKey: Keys.allowDisplaysToSleep)
            refreshNow()
        }
    }
    @Published var useLowPowerModeWithLidClosed: Bool {
        didSet {
            defaults.set(
                useLowPowerModeWithLidClosed,
                forKey: Keys.useLowPowerModeWithLidClosed
            )
            refreshNow()
        }
    }
    @Published private(set) var lowPowerModeMessage: String?
    @Published private(set) var currentPower = PowerState(
        onBattery: false,
        batteryPercent: 100,
        thermal: .nominal,
        trusted: false
    )
    @Published private(set) var availableUpdate: StableUpdateRelease?
    @Published private(set) var holdReleaseFailure: String?
    @Published private(set) var automaticUpdateInProgress = false
    @Published private(set) var releaseConstraint: MenuHeaderCopy.ReleaseConstraint?
    @Published private(set) var agentHooks = AgentID.allCases.map {
        AgentHookHealth(
            id: $0.rawValue,
            name: $0.displayName,
            state: .connecting,
            details: []
        )
    }
    @Published private(set) var hookActionInProgress = false {
        didSet {
            guard oldValue, !hookActionInProgress else { return }
            Task { [weak self] in self?.applyNextQueuedAgentChoice() }
        }
    }
    @Published private var queuedAgentChoices: [(id: String, watched: Bool)] = []
    @Published private(set) var hookMessage: String?
    private var uninstallCycle = AgentUninstallCycle()
    @Published private(set) var launchAtLogin = false
    @Published private(set) var launchAtLoginChoiceWasSaved = false
    @Published private(set) var showLaunchAtLoginOnboarding = false
    @Published private(set) var loginItemUpdateInProgress = false
    @Published private(set) var loginItemMessage: String?
    @Published private(set) var lidCloseDisplaySleepInProgress = false
    @Published private(set) var lidCloseDisplaySleepMessage: String?
    @Published private(set) var uninstallState: UninstallState = .idle
    @Published private(set) var uninstallInProgress = false
    @Published private(set) var uninstallReportIsPresented = false
    @Published private(set) var updateState: OneClickUpdateState = .idle
    @Published private(set) var updateInProgress = false
    @Published private(set) var updateConfirmationSurface: UpdateConfirmationSurface?
    @Published private(set) var updateCompletionReport: UpdateCompletionReport?
    @Published private(set) var keepWorkingWithLidClosed: Bool {
        didSet {
            defaults.set(
                keepWorkingWithLidClosed,
                forKey: HoldSettingsPreferenceKey.closedLidEnabled
            )
        }
    }
    @Published var batteryFloor: Double {
        didSet { defaults.set(batteryFloor, forKey: Keys.batteryFloor) }
    }
    @Published private(set) var desktopAlerts: Bool
    @Published var needsYouAlerts: Bool {
        didSet { defaults.set(needsYouAlerts, forKey: Keys.needsYouAlerts) }
    }
    @Published var finishedAlerts: Bool {
        didSet { defaults.set(finishedAlerts, forKey: Keys.finishedAlerts) }
    }
    @Published var stoppedForPowerAlerts: Bool {
        didSet { defaults.set(stoppedForPowerAlerts, forKey: Keys.stoppedForPowerAlerts) }
    }
    @Published var wifiDroppedAlerts: Bool {
        didSet { defaults.set(wifiDroppedAlerts, forKey: Keys.wifiDroppedAlerts) }
    }
    @Published var hideProjectNamesInAlerts: Bool {
        didSet { defaults.set(hideProjectNamesInAlerts, forKey: Keys.hideProjectNamesInAlerts) }
    }
    @Published private(set) var desktopAlertAuthorization: DesktopAlertAuthorization = .notDetermined
    @Published private(set) var alertsTipDismissed: Bool

    private enum Keys {
        static let batteryFloor = "batteryFloor"
        static let launchAtLogin = "launchAtLogin"
        static let launchAtLoginOnboardingDismissed = "launchAtLoginOnboardingDismissed"
        static let disconnectedAgents = "disconnectedAgents"
        static let connectedAgentIDsV2 = "connectedAgentIDsV2"
        static let sessionTrackingSuppressions = "sessionTrackingSuppressionsV1"
        static let onlyWhileConnectedToPower = "onlyWhileConnectedToPower"
        static let respectLowPowerMode = "respectLowPowerMode"
        static let allowDisplaysToSleep = "allowDisplaysToSleep"
        static let useLowPowerModeWithLidClosed = "useLowPowerModeWithLidClosed"
        static let snoozyHome = "snoozyHome"
        static let automaticUpdateSnapshot = "automaticUpdateSnapshotV1"
        static let desktopAlerts = "desktopAlerts"
        static let needsYouAlerts = "needsYouAlerts"
        static let finishedAlerts = "finishedAlerts"
        static let stoppedForPowerAlerts = "stoppedForPowerAlerts"
        static let wifiDroppedAlerts = "wifiDroppedAlerts"
        static let hideProjectNamesInAlerts = "hideProjectNamesInAlerts"
        static let alertsTipDismissed = "alertsTipDismissed"
    }

    let defaults: UserDefaults
    private let daemonRecoveryPersistence: UserDefaultsDaemonRecoveryPersistence
    private let storage: SessionStorage
    private let powerAssertion: PowerAsserting
    let loginItemRequester: LaunchAtLoginRequester
    private let loginItemRegistration: LoginItemRegistration
    private let clamshellMonitor: any ClamshellMonitoring
    private let activeDisplayMonitor: any ActiveDisplayMonitoring
    private let displaySleepExecutor: LidCloseDisplaySleepExecutor
    private let readsLiveState: Bool
    private let updateEnvironment: any OneClickUpdateEnvironment
    private let installedUpdateVersion: StableUpdateVersion?
    private let automaticUpdateCoordinator: AutomaticUpdateCoordinator?
    private let updateResultStore = LiveUpdateResultStore()
    private var pauseController: LetItBrewPauseController
    private var lidCloseDisplaySleepCoordinator = LidCloseDisplaySleepCoordinator()
    private var pollTask: Task<Void, Never>?
    private var updateResultTask: Task<Void, Never>?
    private var automaticUpdateTask: Task<Void, Never>?
    private var latestSnapshot: LetItBrewSnapshot?
    private let alertDelivery: any AlertDelivering
    let phoneAlerts: PhoneAlerts
    private var phoneAlertsChanges: AnyCancellable?
    private var builtInDisplayChanges: [AnyCancellable] = []
    private var notchPanel: SnoozyNotchPanel?
    private var previousAlertSnapshot: AlertSnapshot?
    private let networkReachability = NetworkReachability()
    private var latestAppliedSnapshotAt: Date?
    private var daemonConnection: DaemonConnection?
    private var daemonRecoveryTask: Task<Void, Never>?
    private var daemonRecoveryGeneration: UInt64 = 0
    private var daemonRecoveryRequests = DaemonRecoveryRequests()
    private var daemonWasHealthyThisRun = false
    private var daemonHandshakeInFlight = false
    private var daemonHoldRequestState = DaemonHoldRequestState()
    private var requestedLidHold = false
    private var lowPowerRequestState = DaemonHoldRequestState()
    private var requestedLowPowerHold = false
    private var lowPowerSwitchRefused = false
    private var nextLowPowerReleaseRetry = Date.distantPast
    private var lowPowerOwnershipSettlesAt = Date.distantPast
    private var personalLowPowerSources: Set<PowerModeSource> = []
    private var requestedSystemHold = false
    private var awakeStretch = AwakeStretch()
    private(set) var sessionOrder: [String] = []
    private var isDesignPreview = false
    private var phoneAlertHoldGrace = PhoneAlertHoldGrace()
    private var phoneAlertGraceSends: (generation: Int, tasks: [Task<Void, Never>]) = (0, [])
    private var lastDaemonAttempt = Date.distantPast
    private var nextDaemonHealthCheck = Date.distantPast
    private var lastDaemonRecheck = Date.distantPast
    private var daemonRefusedHold = false
    private var sessionTrackingSuppressions: [SessionTrackingSuppression]
    private var wasPausedBeforeUninstall: Bool?
    @Published private var connectedAgentIDs: Set<String> = []
    private var launchPreparations: [AgentLaunchPreparation] = []
    private var launchInspections: [AgentConnectionInspection] = []

    init(
        defaults: UserDefaults = .standard,
        storage: SessionStorage = SessionStorage(),
        powerAssertion: PowerAsserting = IOKitPowerAssertion(),
        loginItemRegistration: LoginItemRegistration = LoginItemRegistration(),
        clamshellMonitor: any ClamshellMonitoring = IOKitClamshellMonitor(),
        activeDisplayMonitor: any ActiveDisplayMonitoring = CoreGraphicsActiveDisplayMonitor(),
        displaySleepCommand: any DisplaySleepCommanding = PMSetDisplaySleepCommand(),
        updateEnvironment: (any OneClickUpdateEnvironment)? = nil,
        installedUpdateVersion: StableUpdateVersion? = nil,
        alertDelivery: (any AlertDelivering)? = nil,
        startsPolling: Bool = true
    ) {
        self.defaults = defaults
        self.alertDelivery = alertDelivery
            ?? (startsPolling ? DesktopAlerts.shared : NoAlertDelivery())
        phoneAlerts = PhoneAlerts(defaults: defaults)
        daemonRecoveryPersistence = UserDefaultsDaemonRecoveryPersistence(
            defaults: defaults
        )
        self.storage = storage
        self.powerAssertion = powerAssertion
        self.loginItemRegistration = loginItemRegistration
        self.clamshellMonitor = clamshellMonitor
        self.activeDisplayMonitor = activeDisplayMonitor
        let resolvedUpdateEnvironment = updateEnvironment ?? LiveOneClickUpdateEnvironment()
        self.updateEnvironment = resolvedUpdateEnvironment
        let resolvedInstalledUpdateVersion = installedUpdateVersion ?? Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ).flatMap { StableUpdateVersion($0 as? String ?? "") }
        self.installedUpdateVersion = resolvedInstalledUpdateVersion
        automaticUpdateCoordinator = resolvedInstalledUpdateVersion.map {
            AutomaticUpdateCoordinator(
                installedVersion: $0,
                environment: resolvedUpdateEnvironment,
                persistence: UserDefaultsAutomaticUpdatePersistence(
                    defaults: defaults,
                    key: Keys.automaticUpdateSnapshot
                )
            )
        }
        availableUpdate = automaticUpdateCoordinator?.availableRelease
        onlyWhileConnectedToPower = Self.persistedBool(
            defaults,
            key: Keys.onlyWhileConnectedToPower,
            fallback: false
        )
        respectLowPowerMode = Self.persistedBool(
            defaults,
            key: Keys.respectLowPowerMode,
            fallback: false
        )
        allowDisplaysToSleep = Self.persistedBool(
            defaults,
            key: Keys.allowDisplaysToSleep,
            fallback: true
        )
        useLowPowerModeWithLidClosed = Self.persistedBool(
            defaults,
            key: Keys.useLowPowerModeWithLidClosed,
            fallback: true
        )
        look = SnoozyLook(defaults: defaults)
        snoozyHome = SnoozyHome(
            storedValue: defaults.string(forKey: Keys.snoozyHome),
            macHasNotch: BuiltInDisplayReading.current().hasNotch
        )
        sessionTrackingSuppressions = Self.loadSessionTrackingSuppressions(
            from: defaults
        )
        displaySleepExecutor = LidCloseDisplaySleepExecutor(command: displaySleepCommand)
        loginItemRequester = LaunchAtLoginRequester(
            registration: loginItemRegistration,
            persistence: UserDefaultsLaunchAtLoginChoicePersistence(
                defaults: defaults
            )
        )
        let migratedSettings = LetItBrewSettingsMigrator.migrateIfNeeded(
            using: UserDefaultsLetItBrewSettingsMigrationPersistence(defaults: defaults)
        )
        let loadedPauseController = LetItBrewPauseController(
            persistence: UserDefaultsLetItBrewPausePersistence(defaults: defaults),
            manualSessions: startsPolling
                ? FileManualSessionPersistence() as any ManualSessionPersisting
                : NoManualSessionPersistence(),
            bootSessionID: BootSession.currentID()
        )
        pauseController = loadedPauseController
        isPaused = loadedPauseController.isPaused
        readsLiveState = startsPolling
        keepWorkingWithLidClosed = migratedSettings.isClosedLidEnabled
        batteryFloor = (Self.persistedDouble(
            defaults, key: Keys.batteryFloor, allowed: 5...50, fallback: 20
        ) / 5).rounded() * 5
        let alertDefaults = AlertSettings()
        desktopAlerts = Self.persistedBool(
            defaults, key: Keys.desktopAlerts, fallback: alertDefaults.desktopAlerts
        )
        needsYouAlerts = Self.persistedBool(
            defaults, key: Keys.needsYouAlerts, fallback: alertDefaults.needsYou
        )
        finishedAlerts = Self.persistedBool(
            defaults, key: Keys.finishedAlerts, fallback: alertDefaults.finished
        )
        stoppedForPowerAlerts = Self.persistedBool(
            defaults, key: Keys.stoppedForPowerAlerts, fallback: alertDefaults.stoppedForPower
        )
        wifiDroppedAlerts = Self.persistedBool(
            defaults, key: Keys.wifiDroppedAlerts, fallback: alertDefaults.wifiDropped
        )
        hideProjectNamesInAlerts = Self.persistedBool(
            defaults, key: Keys.hideProjectNamesInAlerts, fallback: alertDefaults.hideProjectNames
        )
        alertsTipDismissed = defaults.bool(forKey: Keys.alertsTipDismissed)
        phoneAlertsChanges = phoneAlerts.objectWillChange.sink { [weak self] in
            self?.objectWillChange.send()
        }
        launchAtLoginChoiceWasSaved = defaults.object(forKey: Keys.launchAtLogin) != nil
        launchAtLogin = defaults.bool(forKey: Keys.launchAtLogin)
        showLaunchAtLoginOnboarding = !launchAtLoginChoiceWasSaved
            && !defaults.bool(forKey: Keys.launchAtLoginOnboardingDismissed)
        let initialLaunch = Self.initialLaunchDecision(
            defaults: defaults,
            helperPath: Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/snoozy").path,
            home: FileManager.default.homeDirectoryForCurrentUser,
            environment: ProcessInfo.processInfo.environment
        )
        connectedAgentIDs = initialLaunch.decision.selectedAgentIDs
        launchPreparations = initialLaunch.decision.preparations
        launchInspections = initialLaunch.inspections
        presentUnselectedAgents()

        if startsPolling {
            watchBuiltInDisplay()
            networkReachability.start()
            startPolling()
            startPendingUpdateResultPolling()
            runDaemonRecovery(trigger: .automaticLaunch)
            runLaunchPreparations()
            automaticUpdateTask = Task { [weak self] in
                try? await Task.sleep(for: AutomaticUpdateCoordinator.launchDelay)
                guard !Task.isCancelled,
                      let self,
                      let automaticUpdateCoordinator = self.automaticUpdateCoordinator
                else { return }
                self.automaticUpdateInProgress = true
                await automaticUpdateCoordinator.runIfDue(at: Date())
                self.availableUpdate = automaticUpdateCoordinator.availableRelease
                self.automaticUpdateInProgress = false
            }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.notchPanel = SnoozyNotchPanel(model: self)
                WelcomeFlowPresenter.shared.attach(self)
            }
        }
    }

    deinit {
        pollTask?.cancel()
        updateResultTask?.cancel()
        automaticUpdateTask?.cancel()
        daemonRecoveryTask?.cancel()
        powerAssertion.setSystemHold(false, reason: "Snoozy quit")
        powerAssertion.setDisplayHold(false, reason: "Snoozy quit")
        daemonConnection?.invalidate()
    }

    var snoozyPlacement: SnoozyPlacement {
        SnoozyPlacement.resolve(
            home: snoozyHome,
            builtInHasNotch: builtInDisplay.hasNotch,
            builtInIsOnAndMain: builtInDisplay.isMain
        )
    }

    var snoozyIsShown: Bool {
        UninstallStatusItemPresentationPolicy.isInserted(
            state: uninstallState,
            reportIsPresented: uninstallReportIsPresented
        )
    }

    private func watchBuiltInDisplay() {
        refreshBuiltInDisplay()
        let workspace = NSWorkspace.shared.notificationCenter
        builtInDisplayChanges = [
            NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification),
            workspace.publisher(for: NSWorkspace.screensDidWakeNotification),
        ].map {
            $0.debounce(for: .milliseconds(250), scheduler: RunLoop.main)
                .sink { [weak self] _ in self?.refreshBuiltInDisplay() }
        }
    }

    private func refreshBuiltInDisplay() {
        let reading = BuiltInDisplayReading.current()
        if reading != builtInDisplay { builtInDisplay = reading }
        if reading.isActive, lastKnownBuiltInNotch != reading.hasNotch {
            lastKnownBuiltInNotch = reading.hasNotch
        }
        if reading.isActive { applyHomeDefault(macHasNotch: reading.hasNotch) }
    }

    private func applyHomeDefault(macHasNotch: Bool) {
        let home = SnoozyHome(
            storedValue: defaults.string(forKey: Keys.snoozyHome),
            macHasNotch: macHasNotch
        )
        guard home != snoozyHome else { return }
        applyingHomeDefault = true
        snoozyHome = home
        applyingHomeDefault = false
    }

    var notchAvailable: Bool {
        lastKnownBuiltInNotch == true
    }

    var menuBarAccessibilityLabel: String {
        "Snoozy, \(menuBarToolTip)"
    }

    var isHolding: Bool {
        ownsHold
    }

    var isEnabled: Bool {
        !isPaused
    }

    var daemonNeedsSetupAttention: Bool {
        ClosedLidSetupAttentionPolicy.needsAttention(
            closedLidEnabled: keepWorkingWithLidClosed,
            recoveryState: daemonRecoveryState,
            reconnectPending: daemonReconnectGrace.isPending
        )
    }

    func setKeepWorkingWithLidClosed(_ enabled: Bool) {
        keepWorkingWithLidClosed = enabled
        if !enabled {
            phoneAlertHoldGrace.end()
            requestedLidHold = false
            synchronizeDaemonHold()
            if !daemonAvailable {
                applyDaemonRecoveryState(.deferredUntilEnabled)
            }
        } else if !daemonAvailable {
            runDaemonRecovery(trigger: .automaticLaunch)
        }
        refreshNow()
    }

    func refreshNow() {
        guard readsLiveState else { return }
        Task { [weak self] in
            await self?.pollOnce()
        }
    }

    @discardableResult
    func allowMacToSleep() -> Bool {
        pauseController.pause()
        isPaused = true
        keepAwakeRow = nil
        manualSessionHeaderDetail = nil
        phoneAlertHoldGrace.end()
        requestedSystemHold = false
        let systemReleased = powerAssertion.setSystemHold(false, reason: "Released by user")
        let displayReleased = powerAssertion.setDisplayHold(false, reason: "Released by user")
        requestedLidHold = false
        synchronizeDaemonHold()
        updateHoldOwnership()
        updateHoldReleaseFailure(
            systemReleased: systemReleased,
            displayReleased: displayReleased
        )
        refreshNow()
        return systemReleased && displayReleased
    }

    func setEnabled(_ enabled: Bool) {
        if enabled {
            holdReleaseFailure = nil
            resumeLetItBrew()
        } else {
            let retryingRelease = holdReleaseFailure != nil
            let shouldReplaceConnection = retryingRelease
                && daemonHoldRequestState.prepareReleaseRetry(
                    at: Date(),
                    timeout: 2
                )
            if shouldReplaceConnection, daemonAvailable {
                markDaemonUnavailable(
                    "The closed-lid service did not confirm the sleep-hold change in time."
                )
            }
            allowMacToSleep()
            guard shouldReplaceConnection else { return }
            if !daemonAvailable,
               !daemonHandshakeInFlight,
               daemonRecoveryTask == nil {
                connectToDaemon()
            }
        }
    }

    func releaseHoldsAwaitingConfirmation() async -> Bool {
        let daemonConfirmationRequired = daemonAvailable
        let localHoldsReleased = allowMacToSleep()
        guard daemonConfirmationRequired else { return localHoldsReleased }

        await waitForDaemonHoldRequest()
        let daemonReleased = !daemonHoldRequestState.isInFlight
            && daemonAvailable
            && daemonHoldRequestState.isReleaseConfirmed
        return localHoldsReleased && daemonReleased
    }

    private func waitForDaemonHoldRequest() async {
        for _ in 0..<20 where daemonHoldRequestState.isInFlight {
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    private lazy var uninstallCoordinator = UninstallCoordinator(environment: self)

    private lazy var updateCoordinator: OneClickUpdateCoordinator? = {
        guard let installedUpdateVersion else { return nil }
        return OneClickUpdateCoordinator(
            installedVersion: installedUpdateVersion,
            environment: updateEnvironment
        )
    }()

    func presentAvailableUpdate(on surface: UpdateConfirmationSurface) {
        guard let release = availableUpdate, let updateCoordinator else { return }
        updateCoordinator.present(release)
        updateState = updateCoordinator.state
        if case .available = updateState {
            updateConfirmationSurface = surface
        }
    }

    var updateBlocksOtherActions: Bool {
        if updateInProgress || updateCompletionReport != nil { return true }
        return switch updateState {
        case .available, .readyToQuit:
            true
        case .idle, .checking, .upToDate, .installing, .failed:
            false
        }
    }

    func checkForUpdates() {
        runUpdate(
            beginning: .checking,
            availableConfirmationSurface: .settings
        ) { await $0.check() }
    }

    func confirmUpdate() {
        guard case .available(let release) = updateState else { return }
        runUpdate(beginning: .installing(release)) { await $0.confirmInstall() }
    }

    func cancelUpdate(from surface: UpdateConfirmationSurface) {
        guard !updateInProgress, updateConfirmationSurface == surface else { return }
        if let updateCoordinator {
            updateCoordinator.cancelInstall()
            updateState = updateCoordinator.state
        } else {
            updateState = .idle
        }
        updateConfirmationSurface = nil
    }

    func retryUpdate() {
        guard case .failed(_, let retry) = updateState else { return }
        let beginning: OneClickUpdateState = switch retry {
        case .check:
            .checking
        case .install(let release):
            .installing(release)
        }
        let availableConfirmationSurface: UpdateConfirmationSurface? = switch retry {
        case .check:
            .settings
        case .install:
            nil
        }
        runUpdate(
            beginning: beginning,
            availableConfirmationSurface: availableConfirmationSurface
        ) { await $0.retry() }
    }

    func dismissUpdateStatus() {
        guard !updateInProgress else { return }
        if let updateCoordinator {
            updateCoordinator.dismissStatus()
            updateState = updateCoordinator.state
        } else {
            updateState = .idle
        }
        updateConfirmationSurface = nil
    }

    func updateDiagnostic(for failure: OneClickUpdateFailure) -> String {
        failure.diagnostic
    }

    func revealUpdateLog(_ report: UpdateCompletionReport) {
        guard let logFile = report.logFile else { return }
        NSWorkspace.shared.activateFileViewerSelecting([logFile])
    }

    func dismissUpdateCompletionReport() {
        guard let report = updateCompletionReport else { return }
        updateResultStore.dismiss(report)
        updateCompletionReport = nil
    }

    private func runUpdate(
        beginning state: OneClickUpdateState,
        availableConfirmationSurface: UpdateConfirmationSurface? = nil,
        _ operation: @escaping (OneClickUpdateCoordinator) async -> Void
    ) {
        guard !updateInProgress,
              !uninstallInProgress,
              uninstallState != .awaitingConfirmation,
              !hookActionInProgress,
              !loginItemUpdateInProgress,
              updateCompletionReport == nil
        else { return }
        guard let updateCoordinator else {
            updateConfirmationSurface = nil
            updateState = .failed(
                OneClickUpdateFailure(
                    kind: .discovery,
                    message: "Snoozy couldn't identify its installed version. Nothing was changed.",
                    diagnostic: "CFBundleShortVersionString is missing or is not canonical major.minor.patch"
                ),
                retry: .check
            )
            return
        }

        updateInProgress = true
        updateConfirmationSurface = nil
        updateState = state
        Task { [weak self] in
            guard let self else { return }
            await operation(updateCoordinator)
            self.updateState = updateCoordinator.state
            self.automaticUpdateCoordinator?.recordInteractiveState(self.updateState)
            self.availableUpdate = self.automaticUpdateCoordinator?.availableRelease
            self.updateInProgress = false
            if case .available = self.updateState {
                self.updateConfirmationSurface = availableConfirmationSurface
            } else {
                self.updateConfirmationSurface = nil
            }
            if case .readyToQuit = self.updateState {
                DispatchQueue.main.async {
                    NSApp.terminate(nil)
                }
            }
        }
    }

    private func startPendingUpdateResultPolling() {
        updateResultTask?.cancel()
        let store = updateResultStore
        updateResultTask = Task { [weak self] in
            var pendingWorkspace: URL?
            for _ in 0..<240 {
                guard !Task.isCancelled else { return }
                let scan = await Task.detached(priority: .utility) {
                    store.scan()
                }.value
                guard let self else { return }
                switch scan {
                case .none:
                    return
                case .waiting(let workspace):
                    pendingWorkspace = workspace
                case .report(let report):
                    self.updateCompletionReport = report
                    return
                }
                try? await Task.sleep(for: .milliseconds(250))
            }
            guard let self, let pendingWorkspace else { return }
            self.updateCompletionReport = store.timedOutReport(for: pendingWorkspace)
        }
    }

    func beginUninstall() {
        guard UninstallPauseRestorationPolicy.canBegin(state: uninstallState)
        else { return }
        let wasPaused = isPaused
        if runUninstall({ await $0.beginPrecheck() }) {
            wasPausedBeforeUninstall = wasPaused
        }
    }

    func retryUninstall() {
        _ = runUninstall { await $0.retryPrecheck() }
    }

    func confirmUninstall() {
        _ = runUninstall { await $0.confirm() }
    }

    func cancelUninstall() {
        uninstallCoordinator.cancel()
        uninstallState = uninstallCoordinator.state
        let shouldResume = UninstallPauseRestorationPolicy
            .shouldResumeAfterCancellation(
                wasPausedBeforeUninstall: wasPausedBeforeUninstall
            )
        wasPausedBeforeUninstall = nil
        if shouldResume {
            resumeLetItBrew()
        }
    }

    func resumeAfterBlockedUninstall() {
        guard case .blocked = uninstallState, !uninstallInProgress else { return }
        uninstallCoordinator.cancel()
        uninstallState = uninstallCoordinator.state
        wasPausedBeforeUninstall = nil
        resumeLetItBrew()
    }

    func acknowledgeUninstallReport() {
        guard case .report = uninstallState else { return }
        uninstallCoordinator.acknowledgeReport()
        uninstallState = uninstallCoordinator.state
        uninstallReportIsPresented = false
        wasPausedBeforeUninstall = nil
        terminateAfterUninstallUISettles()
    }

    func uninstallReportDidAppear() {
        guard case .report = uninstallState else { return }
        uninstallReportIsPresented = true
    }

    func uninstallReportDidDisappear() {
        uninstallReportIsPresented = false
    }

    func uninstallDiagnostic(for failures: [UninstallFailure]) -> String {
        failures
            .map { "\($0.step.rawValue): \($0.diagnostic)" }
            .joined(separator: "\n")
    }

    private func runUninstall(
        _ operation: @escaping (UninstallCoordinator) async -> Void
    ) -> Bool {
        guard !uninstallInProgress,
              !hookActionInProgress,
              !loginItemUpdateInProgress,
              !updateBlocksOtherActions
        else { return false }
        uninstallInProgress = true
        Task { [weak self] in
            guard let self else { return }
            await operation(self.uninstallCoordinator)
            self.uninstallInProgress = false
            self.uninstallState = self.uninstallCoordinator.state
            if self.uninstallState == .finished {
                self.wasPausedBeforeUninstall = nil
                self.terminateAfterUninstallUISettles()
            }
        }
        return true
    }

    private func terminateAfterUninstallUISettles() {
        DispatchQueue.main.async {
            NSApp.terminate(nil)
        }
    }

    func resumeLetItBrew() {
        pauseController.resume()
        isPaused = false
        holdReleaseFailure = nil
        refreshNow()
    }

    func startManualSession(_ length: ManualSessionLength) {
        guard !uninstallInProgress, uninstallState == .idle else { return }
        pauseController.startManualSession(length, now: Date())
        if isPaused, !pauseController.isPaused {
            isPaused = false
            holdReleaseFailure = nil
        }
        reapplyLatestSnapshot()
        refreshNow()
    }

    func extendManualSession() {
        pauseController.extendManualSession(now: Date())
        reapplyLatestSnapshot()
    }

    func endManualSession() {
        pauseController.endManualSession()
        reapplyLatestSnapshot()
        refreshNow()
    }

    func releaseLetItBrewHolds() {
        allowMacToSleep()
    }

    func retryDaemonConnection() {
        runDaemonRecovery(trigger: .userRequestedRetry)
    }

    func setUpDaemon() {
        runDaemonRecovery(trigger: .userRequestedSetup)
    }

    func turnOnClosedLidService() {
        keepWorkingWithLidClosed = true
        runDaemonRecovery(trigger: .userRequestedSetup)
        refreshNow()
    }

    func revealSessionFolder() {
        NSWorkspace.shared.open(SessionStorage.sessionsDirectory)
    }

    func bringSessionForward(agentPID: Int32) {
        if !SessionHostActivator.activate(agentPID: agentPID) {
            Self.logger.notice("No app was found for the selected session's agent process.")
        }
    }

    func stopTrackingSession(id: String, toolID: String) {
        guard let session = latestSnapshot?.sessions.first(where: {
            $0.id == id && $0.tool.caseInsensitiveCompare(toolID) == .orderedSame
        }) else {
            return
        }
        sessionTrackingSuppressions.removeAll {
            $0.sessionID == id && $0.toolID == session.tool.lowercased()
        }
        sessionTrackingSuppressions.append(SessionTrackingSuppression(session: session))
        sessionTrackingSuppressions.sort {
            ($0.toolID, $0.sessionID) < ($1.toolID, $1.sessionID)
        }
        saveSessionTrackingSuppressions()
        reapplyLatestSnapshot()
    }

    func refreshAgentHooks() {
        refreshAgentHooks(agentIDs: connectedAgentIDs)
    }

    func refreshAgentConnections() {
        guard !hookActionInProgress, !uninstallInProgress, !updateBlocksOtherActions else { return }
        let failedCleanupIDs = Set(agentHooks.compactMap { health in
            !connectedAgentIDs.contains(health.id) && health.disposition == .disconnectFailed
                ? health.id
                : nil
        })
        guard !failedCleanupIDs.isEmpty else {
            refreshAgentHooks()
            return
        }

        disconnectAgents(failedCleanupIDs) { [weak self] _ in
            self?.refreshAgentHooks()
        }
        if !hookActionInProgress {
            refreshAgentHooks()
        }
    }

    func refreshCodexTrustIfNeeded() {
        guard let codex = agentHooks.first(where: { $0.id == "codex" }),
              CodexTrustAutoRefreshPolicy.shouldRefresh(
                  state: codex.state,
                  disposition: codex.disposition,
                  isCodexSelected: connectedAgentIDs.contains(AgentID.codex.rawValue)
              )
        else { return }
        refreshAgentHooks(agentIDs: ["codex"])
    }

    func applicationDidBecomeActive() {
        refreshDesktopAlertAuthorization()
        refreshCodexTrustIfNeeded()
        refreshBackgroundHelper(trigger: .appActivated)
    }

    func refreshBackgroundHelper(
        trigger: DaemonRecoveryTrigger = .recheck
    ) {
        guard keepWorkingWithLidClosed,
              !uninstallInProgress,
              !updateBlocksOtherActions,
              !automaticUpdateInProgress
        else { return }

        switch DaemonBackgroundRefreshPolicy.action(
            recoveryInFlight: daemonRecoveryTask != nil,
            handshakeInFlight: daemonHandshakeInFlight,
            holdRequestInFlight: daemonHoldRequestState.isInFlight,
            daemonAvailable: daemonAvailable
        ) {
        case .none:
            break
        case .synchronizeHold:
            synchronizeDaemonHold(force: true)
        case .recover:
            runDaemonRecovery(trigger: trigger)
        }
    }

    private func refreshAgentHooks(
        agentIDs: Set<String>,
        messageAfterRefresh: String? = nil
    ) {
        guard !hookActionInProgress, !uninstallInProgress, !updateBlocksOtherActions else { return }
        let requested = agentIDs
            .intersection(Set(AgentID.allCases.map(\.rawValue)))
            .intersection(connectedAgentIDs)
        guard !requested.isEmpty else { return }
        let helperPath = helperURL.path
        let home = FileManager.default.homeDirectoryForCurrentUser
        let environment = ProcessInfo.processInfo.environment
        let codexExecutable = CodexExecutableLocator.locate()
        let appVersion = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "development"
        let disconnected = Set(AgentID.allCases.map(\.rawValue)).subtracting(connectedAgentIDs)
        let mutationDecision = AutomaticHookMutationPolicy.evaluate(
            appBundleURL: Bundle.main.bundleURL
        )
        hookActionInProgress = true
        hookMessage = nil
        agentHooks = agentHooks.map { health in
            guard requested.contains(health.id) else { return health }
            return AgentHookHealth(id: health.id, name: health.name, state: .connecting, details: [])
        }
        Task { [weak self] in
            let refresh = await Task.detached(priority: .utility) {
                Self.connectAgentHooks(
                    cliPath: helperPath,
                    home: home,
                    environment: environment,
                    codexExecutable: codexExecutable,
                    appVersion: appVersion,
                    disconnected: disconnected,
                    agentIDs: requested,
                    mutationDecision: mutationDecision
                )
            }.value
            guard let self else { return }
            let refreshed = Dictionary(uniqueKeysWithValues: refresh.health.map { ($0.id, $0) })
            self.agentHooks = self.agentHooks.map { refreshed[$0.id] ?? $0 }
            self.hookActionInProgress = false
            if !refresh.changedAgents.isEmpty {
                self.hookMessage = "Connected \(refresh.changedAgents.joined(separator: " and ")). Restart agent sessions that were already open."
            } else {
                self.hookMessage = messageAfterRefresh
            }
        }
    }

    func uninstallHooks() {
        beginUninstallHooks(removalIDs: uninstallCycle.beginFresh())
    }

    func retryUninstallHooks() {
        let retryIDs = uninstallCycle.beginRetry()
        guard !retryIDs.isEmpty else { return }
        beginUninstallHooks(removalIDs: retryIDs)
    }

    private func beginUninstallHooks(removalIDs: Set<String>) {
        queuedAgentChoices = []
        AgentUninstallHooksCoordinator.performAsync(
            selected: connectedAgentIDs,
            persist: { next in persistConnectedAgentIDs(next) },
            refreshVisibility: { next in reapplyLatestSnapshot(connectedAgentIDs: next) },
            launchRemoval: { _, completion in
                disconnectAgents(removalIDs, uninstallingAll: true, completion: completion)
            },
            handleCompletion: { [weak self] completion in
                self?.uninstallCycle.record(completion)
            }
        )
    }

    func disconnectAgent(_ id: String) {
        AgentConnectionActionCoordinator.perform(
            .disconnect,
            id: id,
            selected: connectedAgentIDs,
            persist: { next in persistConnectedAgentIDs(next) },
            refreshVisibility: { next in
                reapplyLatestSnapshot(connectedAgentIDs: next)
            },
            launchHelper: { _, id in disconnectAgents([id]) }
        )
    }

    func connectAgent(_ id: String) {
        AgentConnectionActionCoordinator.perform(
            .connect,
            id: id,
            selected: connectedAgentIDs,
            persist: { next in persistConnectedAgentIDs(next) },
            refreshVisibility: { next in
                reapplyLatestSnapshot(connectedAgentIDs: next)
            },
            launchHelper: { _, id in
                refreshAgentHooks(agentIDs: [id])
            }
        )
    }

    func isAgentWatched(_ id: String) -> Bool {
        queuedAgentChoices.last { $0.id == id }?.watched ?? connectedAgentIDs.contains(id)
    }

    func setAgent(_ id: String, watched: Bool) {
        guard !hookActionInProgress else {
            queuedAgentChoices.append((id, watched))
            return
        }
        if watched {
            connectAgent(id)
        } else {
            disconnectAgent(id)
        }
    }

    private func applyNextQueuedAgentChoice() {
        guard !hookActionInProgress else { return }
        guard !uninstallInProgress, !updateBlocksOtherActions else {
            queuedAgentChoices = []
            return
        }
        while !queuedAgentChoices.isEmpty {
            let first = queuedAgentChoices[0]
            let watched = queuedAgentChoices.last { $0.id == first.id }?.watched ?? first.watched
            queuedAgentChoices.removeAll { $0.id == first.id }
            guard connectedAgentIDs.contains(first.id) != watched else { continue }
            setAgent(first.id, watched: watched)
            if hookActionInProgress { return }
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        guard !loginItemUpdateInProgress, !uninstallInProgress, !updateBlocksOtherActions else { return }
        loginItemUpdateInProgress = true
        loginItemMessage = nil
        let requester = loginItemRequester
        Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) {
                requester.request(enabled)
            }.value
            guard let self else { return }
            self.loginItemUpdateInProgress = false
            switch result {
            case .failed(let failure):
                self.loginItemMessage = failure.message
            case .succeeded(let enabled):
                self.launchAtLogin = enabled
                self.launchAtLoginChoiceWasSaved = true
                self.showLaunchAtLoginOnboarding = false
                self.defaults.set(true, forKey: Keys.launchAtLoginOnboardingDismissed)
            }
        }
    }

    var showsAlertsTip: Bool {
        AlertsTipPolicy.isShown(dismissed: alertsTipDismissed, desktopAlerts: desktopAlerts)
    }

    var hasAlertChannel: Bool { desktopAlerts || phoneAlerts.isWorking }

    func setDesktopAlerts(_ enabled: Bool) {
        desktopAlerts = enabled
        defaults.set(enabled, forKey: Keys.desktopAlerts)
        if enabled { dismissAlertsTip() }
        guard enabled, readsLiveState else { return }
        Task { [weak self] in
            let authorization = await DesktopAlerts.shared.requestAuthorization()
            self?.desktopAlertAuthorization = authorization
        }
    }

    func refreshDesktopAlertAuthorization() {
        guard desktopAlerts, readsLiveState else { return }
        Task { [weak self] in
            let authorization = await DesktopAlerts.shared.authorization()
            self?.desktopAlertAuthorization = authorization
        }
    }

    func dismissAlertsTip() {
        alertsTipDismissed = true
        defaults.set(true, forKey: Keys.alertsTipDismissed)
    }

    func dismissLaunchAtLoginOnboarding() {
        showLaunchAtLoginOnboarding = false
        defaults.set(true, forKey: Keys.launchAtLoginOnboardingDismissed)
    }

    func openLoginItemSettings() {
        guard !isDesignPreview else { return }
        loginItemRegistration.openSystemSettings()
    }

    private func startPolling() {
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.pollOnce()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    var helperURL: URL {
        Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/snoozy")
    }

    private func persistConnectedAgentIDs(_ ids: Set<String>) {
        let supported = Set(AgentID.allCases.map(\.rawValue))
        let next = ids.intersection(supported)
        connectedAgentIDs = next
        if !next.isEmpty { uninstallCycle.beginPositiveIntent() }
        defaults.set(next.sorted(), forKey: Keys.connectedAgentIDsV2)
    }

    private func presentUnselectedAgents() {
        agentHooks = agentHooks.map { health in
            guard !connectedAgentIDs.contains(health.id) else { return health }
            return AgentHookHealth(
                id: health.id,
                name: health.name,
                state: .actionNeeded,
                details: ["Disconnected. Choose Connect to use this agent with Snoozy."],
                disposition: .intentionallyDisconnected
            )
        }
    }

    private func disconnectAgents(
        _ ids: Set<String>,
        uninstallingAll: Bool = false,
        completion: (([AgentHelperOperationResult]) -> Void)? = nil
    ) {
        guard !hookActionInProgress, !uninstallInProgress, !updateBlocksOtherActions else { return }
        let requested = ids.intersection(Set(AgentID.allCases.map(\.rawValue)))
        guard !requested.isEmpty else { return }
        let mutationDecision = AutomaticHookMutationPolicy.evaluate(
            appBundleURL: Bundle.main.bundleURL
        )
        if case .actionNeeded(let details) = mutationDecision {
            agentHooks = agentHooks.map { health in
                guard requested.contains(health.id) else { return health }
                return AgentHookHealth(
                    id: health.id,
                    name: health.name,
                    state: .actionNeeded,
                        details: details,
                    disposition: .disconnectFailed
                )
            }
            hookMessage = details.joined(separator: " ")
            return
        }
        let helperURL = helperURL
        hookActionInProgress = true
        hookMessage = nil
        Task { [weak self] in
            let results = await Task.detached(priority: .userInitiated) {
                AgentHelperBatchRunner.run(
                    executableURL: helperURL,
                    command: "uninstall",
                    agentIDs: requested.sorted(),
                    timeout: 5
                )
            }.value
            guard let self else { return }
            self.hookActionInProgress = false
            let uninstallCompletion = uninstallingAll
                ? AgentUninstallHooksCoordinator.complete(results)
                : nil
            let uninstallRows = uninstallCompletion.map {
                Dictionary(uniqueKeysWithValues: $0.rows.map { ($0.agentID, $0) })
            } ?? [:]
            let followUps = AgentDisconnectCompletionPolicy.followUps(for: results)
            let actionCompletions = Dictionary(uniqueKeysWithValues: results.map {
                ($0.agentID, AgentConnectionActionCoordinator.complete(
                    .disconnect, id: $0.agentID, selectedAgentIDs: self.connectedAgentIDs, result: $0
                ))
            })
            let followUpByAgent = Dictionary(uniqueKeysWithValues: followUps.map { followUp in
                switch followUp {
                case .markDisconnected(let agentID):
                    (agentID, followUp)
                case .showFailure(let result):
                    (result.agentID, followUp)
                }
            })
            self.agentHooks = self.agentHooks.map { health in
                if let row = uninstallRows[health.id] {
                    return AgentHookHealth(
                        id: health.id,
                        name: health.name,
                        state: row.state,
                        details: row.details,
                        disposition: row.disposition
                    )
                }
                guard let followUp = followUpByAgent[health.id] else { return health }
                switch followUp {
                case .markDisconnected:
                    return AgentHookHealth(
                        id: health.id,
                        name: health.name,
                        state: .actionNeeded,
                        details: ["Disconnected. Choose Connect to use this agent with Snoozy."],
                        disposition: .intentionallyDisconnected
                    )
                case .showFailure(let result):
                    let completion = actionCompletions[result.agentID]
                    return AgentHookHealth(
                        id: health.id,
                        name: health.name,
                        state: completion?.state ?? .couldNotConnect,
                        details: [
                            completion?.details.first ?? Self.disconnectFailureMessage([result]),
                            "The connection is deselected. Choose Disconnect again to retry removal.",
                        ],
                        disposition: completion?.disposition ?? .disconnectFailed
                    )
                }
            }

            let successful = results.filter(\.succeeded).map {
                AgentID(rawValue: $0.agentID)?.displayName ?? $0.agentID
            }
            let failed = results.filter { !$0.succeeded }
            let message: String
            if failed.isEmpty {
                message = "Disconnected \(successful.sorted().joined(separator: " and "))."
            } else if successful.isEmpty {
                message = Self.disconnectFailureMessage(failed)
            } else {
                message = "Disconnected \(successful.sorted().joined(separator: " and ")). \(Self.disconnectFailureMessage(failed))"
            }
            self.hookMessage = message
            completion?(results)
        }
    }

    private nonisolated static func runHelper(
        at path: String,
        arguments: [String],
        input: Data? = nil
    ) -> HelperRunResult {
        guard FileManager.default.isExecutableFile(atPath: path) else {
            return HelperRunResult(
                status: -1,
                output: "Snoozy’s built-in command is missing.",
                timedOut: false
            )
        }
        let result = BoundedProcessRunner.run(
            executableURL: URL(fileURLWithPath: path),
            arguments: arguments,
            input: input,
            timeout: 5
        )
        let output = result.timedOut
            ? "Snoozy timed out checking this agent. Choose Refresh Connections."
            : result.launchError ?? String(decoding: result.output, as: UTF8.self)
        return HelperRunResult(
            status: result.status,
            output: output,
            timedOut: result.timedOut
        )
    }

    private nonisolated static func initialLaunchDecision(
        defaults: UserDefaults,
        helperPath: String,
        home: URL,
        environment: [String: String]
    ) -> InitialAgentLaunch {
        let persisted: AgentPersistedSelection
        if defaults.object(forKey: Keys.connectedAgentIDsV2) == nil {
            persisted = .missing
        } else if let values = defaults.stringArray(forKey: Keys.connectedAgentIDsV2) {
            persisted = .values(values)
        } else {
            persisted = .malformed
        }
        let registryURL = home.appendingPathComponent("Library/Application Support/Snoozy/agent-hook-targets.json")
        let registry = AgentLiveDiskReader.readRegistry(at: registryURL)
        let inspections = AgentID.allCases.map { agent -> AgentConnectionInspection in
            let inspected = AgentLiveDiskReader.inspect(
                agent: agent,
                registry: registry,
                defaultTarget: configuredTarget(agent: agent, home: home, environment: environment),
                helperPath: helperPath
            )
            return AgentConnectionInspection(
                agentID: agent.rawValue,
                state: inspected.state,
                hasRecordedTarget: inspected.usedRecordedTarget,
                exactTargetSnapshot: inspected.snapshot,
                selectedTarget: inspected.target
            )
        }
        let decision = AgentConnectionMigration.migrate(
            persisted: persisted,
            legacyDisconnected: Set(defaults.stringArray(forKey: Keys.disconnectedAgents) ?? []),
            inspections: inspections,
            legacyMigratableAgentIDs: [AgentID.claude.rawValue, AgentID.codex.rawValue]
        )
        AgentConnectionMigration.persist(
            decision.selectedAgentIDs,
            writeV2: { defaults.set($0, forKey: Keys.connectedAgentIDsV2) },
            removeLegacy: { defaults.removeObject(forKey: Keys.disconnectedAgents) }
        )
        return InitialAgentLaunch(decision: decision, inspections: inspections)
    }

    nonisolated static func configuredTarget(
        agent: AgentID,
        home: URL,
        environment: [String: String]
    ) -> URL {
        switch agent {
        case .claude: ClaudeHooks.settingsURL(home: home)
        case .codex: CodexHooks.hooksURL(home: home, environment: environment)
        case .opencode: OpenCodePlugin.pluginURL(home: home, environment: environment)
        case .pi: PiExtension.extensionURL(home: home, environment: environment)
        case .copilot: CopilotHooks.hooksURL(home: home, environment: environment)
        case .cursor: CursorHooks.hooksURL(home: home)
        case .gemini: GeminiHooks.settingsURL(home: home, environment: environment)
        case .qwen: QwenHooks.settingsURL(home: home, environment: environment)
        case .kimi: KimiHooks.configURL(home: home, environment: environment)
        }
    }

    private func runLaunchPreparations() {
        guard !hookActionInProgress else { return }
        hookActionInProgress = true
        let preparations = launchPreparations
        let inspections = launchInspections
        let selectedAgentIDs = connectedAgentIDs
        launchPreparations = []
        let executable = helperURL.path
        let codexExecutable = CodexExecutableLocator.locate()
        let home = FileManager.default.homeDirectoryForCurrentUser
        let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "development"
        let work = Task.detached {
            let outcomes = AgentLaunchOutcomeCoordinator.execute(
                preparations,
                runRecorded: { agentID in
                    let result = Self.runHelper(at: executable, arguments: ["install", agentID])
                    return result.status == 0 ? .succeeded(changedVendorBytes: true) : .failed(result.output)
                },
                runExact: { preparation in
                    let input = try? JSONEncoder().encode(preparation)
                    let result = Self.runHelper(
                        at: executable,
                        arguments: ["prepare-exact", preparation.agent.rawValue],
                        input: input
                    )
                    return result.status == 0
                        ? .succeeded(changedVendorBytes: preparation.expectedState != .healthyOwned)
                        : .failed(result.output)
                }
            )
            let codexTrust = AgentLaunchOutcomeCoordinator.selectedCodexTrust(
                selectedAgentIDs: selectedAgentIDs,
                inspections: inspections,
                inspect: { target in LiveCodexHookTrustInspection.inspect(
                    executableURL: codexExecutable, hooksURL: target,
                    cwd: home, appVersion: appVersion
                ) }
            )
            let rows = AgentLaunchOutcomeCoordinator.present(
                inspections: inspections,
                selectedAgentIDs: selectedAgentIDs,
                outcomes: outcomes,
                codexTrust: codexTrust
            )
            let requiresRestart = rows.contains { row in
                guard row.state == .connected,
                      case .succeeded(changedVendorBytes: true) = outcomes[row.agentID]
                else { return false }
                return true
            }
            return (rows, requiresRestart)
        }
        Task { [weak self] in
            let (rows, requiresRestart) = await work.value
            guard let self else { return }
            self.hookActionInProgress = false
            guard connectedAgentIDs == selectedAgentIDs else { return }
            let byID = Dictionary(uniqueKeysWithValues: rows.map { ($0.agentID, $0) })
            agentHooks = agentHooks.map { health in
                guard let row = byID[health.id] else { return health }
                return AgentHookHealth(
                    id: health.id, name: health.name, state: row.state,
                    details: row.details, disposition: row.disposition
                )
            }
            if requiresRestart {
                hookMessage = "Restart existing agent sessions to start tracking them."
            }
        }
    }

    private nonisolated static func exactTargetSelection(
        agent: AgentID, home: URL, environment: [String: String]
    ) throws -> ExactTargetSelection {
        let registryURL = home.appendingPathComponent("Library/Application Support/Snoozy/agent-hook-targets.json")
        let registry: AgentInstallRegistry?
        if FileManager.default.fileExists(atPath: registryURL.path) {
            registry = try JSONDecoder().decode(AgentInstallRegistry.self, from: Data(contentsOf: registryURL))
        } else {
            registry = nil
        }
        let configured: URL
        switch agent {
        case .claude: configured = ClaudeHooks.settingsURL(home: home)
        case .codex: configured = CodexHooks.hooksURL(home: home, environment: environment)
        case .opencode: configured = OpenCodePlugin.pluginURL(home: home, environment: environment)
        case .pi: configured = PiExtension.extensionURL(home: home, environment: environment)
        case .copilot: configured = CopilotHooks.hooksURL(home: home, environment: environment)
        case .cursor: configured = CursorHooks.hooksURL(home: home)
        case .gemini: configured = GeminiHooks.settingsURL(home: home, environment: environment)
        case .qwen: configured = QwenHooks.settingsURL(home: home, environment: environment)
        case .kimi: configured = KimiHooks.configURL(home: home, environment: environment)
        }
        return ExactTargetSelection(
            recordedTarget: registry?.targets[agent],
            firstConnectResolvedTarget: AgentLiveDiskReader.firstConnectTarget(
                agent: agent,
                configured: configured
            )
        )
    }

    private nonisolated static func exactDiskObservation(
        agent: AgentID, target: URL, cliPath: String
    ) -> ExactDiskObservation {
        do {
            let capture = try ExactFileCapture.capture(at: target)
            let inspected = AgentExactDiskInspection.inspect(
                agent: agent,
                snapshot: capture.snapshot,
                data: capture.data,
                helperPath: cliPath
            )
            let disk: DiskHookInspection = switch inspected.inspection {
            case .absent:
                .absent
            case .healthyOwned:
                .healthy
            case .repairableOwned:
                .needsConnection(details: inspected.report.map(hookReportDetails) ?? [])
            case .invalid:
                .invalid(details: AgentConfigRecoveryGuidance.details(
                    agentName: agent.displayName,
                    path: target.path
                ))
            }
            return ExactDiskObservation(
                core: .init(snapshot: inspected.snapshot, inspection: inspected.inspection),
                disk: disk
            )
        } catch {
            let snapshot = try! ExactFileSnapshot(path: target.standardizedFileURL.path, exists: false)
            let details = AgentConfigRecoveryGuidance.details(agentName: agent.displayName, path: target.path)
            return ExactDiskObservation(core: .init(snapshot: snapshot, inspection: .invalid), disk: .invalid(details: details))
        }
    }

    private nonisolated static func prepareExact(
        agent: AgentID, cliPath: String, home: URL, environment: [String: String]
    ) -> ExactPreparationResult {
        do {
            let selection = try exactTargetSelection(agent: agent, home: home, environment: environment)
            var helper = HelperRunResult(status: 1, output: "Exact preparation refused: invalid inspection", timedOut: false)
            var latest = DiskHookInspection.invalid(details: [])
            let result = try AgentExactRefreshCoordinator.run(
                agent: agent,
                recordedTarget: selection.recordedTarget,
                firstConnectResolvedTarget: selection.firstConnectResolvedTarget,
                inspect: { target in
                    let observation = exactDiskObservation(agent: agent, target: target, cliPath: cliPath)
                    latest = observation.disk
                    return observation.core
                },
                launch: { launchedAgent, input in
                    helper = runHelper(at: cliPath, arguments: ["prepare-exact", launchedAgent.rawValue], input: input)
                    return helper.status == 0
                }
            )
            return ExactPreparationResult(
                helper: helper,
                changedVendorBytes: result.completion.changedVendorBytes,
                inspection: latest,
                selectedTarget: result.target,
                finalInspection: result.final.inspection
            )
        } catch {
            return ExactPreparationResult(
                helper: HelperRunResult(status: 1, output: "Exact preparation refused: \(error)", timedOut: false),
                changedVendorBytes: false,
                inspection: .invalid(details: []),
                selectedTarget: nil,
                finalInspection: .invalid
            )
        }
    }

    private nonisolated static func inspectClaudeHooks(
        cliPath: String,
        home: URL
    ) -> DiskHookInspection {
        do {
            let selection = try exactTargetSelection(agent: .claude, home: home, environment: [:])
            let target = selection.recordedTarget.map(URL.init(fileURLWithPath:)) ?? selection.firstConnectResolvedTarget
            return exactDiskObservation(agent: .claude, target: target, cliPath: cliPath).disk
        } catch { return .invalid(details: []) }
    }

    private nonisolated static func inspectCodexHooks(
        cliPath: String,
        home: URL,
        environment: [String: String]
    ) -> DiskHookInspection {
        do {
            let selection = try exactTargetSelection(agent: .codex, home: home, environment: environment)
            let target = selection.recordedTarget.map(URL.init(fileURLWithPath:)) ?? selection.firstConnectResolvedTarget
            return exactDiskObservation(agent: .codex, target: target, cliPath: cliPath).disk
        } catch { return .invalid(details: []) }
    }

    private nonisolated static func disconnectedHealth(
        id: String,
        name: String,
        inspection: DiskHookInspection,
        mutationGuidance: [String]?
    ) -> AgentHookHealth {
        switch inspection {
        case .absent:
            return AgentHookHealth(
                id: id,
                name: name,
                state: .actionNeeded,
                details: ["Disconnected. Choose Connect to use this agent with Snoozy."],
                disposition: .intentionallyDisconnected
            )
        case .healthy, .needsConnection:
            return AgentHookHealth(
                id: id,
                name: name,
                state: .couldNotConnect,
                details: [
                    "Snoozy’s hooks are still present, so disconnect did not finish.",
                    "Snoozy will not repair or reinstall them. Choose Disconnect again to retry, or Connect to keep using this agent.",
                ] + (mutationGuidance ?? []),
                disposition: .disconnectFailed
            )
        case .invalid(let details):
            return AgentHookHealth(
                id: id,
                name: name,
                state: .actionNeeded,
                details: details + [
                    "Snoozy will not repair or reinstall this connection. Fix the file, then choose Disconnect again, or choose Connect to keep using this agent."
                ] + (mutationGuidance ?? []),
                disposition: .disconnectFailed
            )
        }
    }

    private nonisolated static func connectAgentHooks(
        cliPath: String,
        home: URL,
        environment: [String: String],
        codexExecutable: URL?,
        appVersion: String,
        disconnected: Set<String>,
        agentIDs: Set<String>,
        mutationDecision: AutomaticHookMutationDecision
    ) -> AgentConnectionRefresh {
        var changedAgents: [String] = []
        var health: [AgentHookHealth] = []
        let mutationGuidance: [String]?
        switch mutationDecision {
        case .eligible:
            mutationGuidance = nil
        case .actionNeeded(let details):
            mutationGuidance = details
        }

        if agentIDs.contains("claude"), disconnected.contains("claude") {
            health.append(disconnectedHealth(
                id: "claude",
                name: "Claude Code",
                inspection: inspectClaudeHooks(cliPath: cliPath, home: home),
                mutationGuidance: mutationGuidance
            ))
        } else if agentIDs.contains("claude") {
            var inspection = inspectClaudeHooks(cliPath: cliPath, home: home)
            var mutation: HelperRunResult?
            if let mutationGuidance {
                let details: [String]
                if case .invalid(let invalidDetails) = inspection {
                    details = invalidDetails + mutationGuidance
                } else {
                    details = mutationGuidance
                }
                health.append(AgentHookHealth(
                    id: "claude", name: "Claude Code", state: .actionNeeded,
                    details: details
                ))
            } else {
                let preparation = prepareExact(agent: .claude, cliPath: cliPath, home: home, environment: environment)
                mutation = preparation.helper
                inspection = preparation.inspection
                let presentation = AgentExactRefreshCoordinator.presentation(agent: .claude, selectedTarget: preparation.selectedTarget ?? home, helperSucceeded: mutation?.status == 0, finalInspection: preparation.finalInspection, changedVendorBytes: preparation.changedVendorBytes)

                switch inspection {
                case .absent:
                    health.append(AgentHookHealth(
                        id: "claude", name: "Claude Code", state: .couldNotConnect,
                        details: connectionFailureDetails(
                            mutation,
                            fallback: ["Snoozy could not add its Claude Code hooks."]
                        )
                    ))
                case .healthy:
                    if !presentation.isConnected {
                        health.append(AgentHookHealth(
                            id: "claude", name: "Claude Code", state: .couldNotConnect,
                            details: connectionFailureDetails(mutation, fallback: ["Snoozy could not prepare its Claude Code connection."])
                        ))
                    } else {
                        if presentation.changedVendorBytes { changedAgents.append("Claude Code") }
                        let details = ["Local CLI and Desktop Code sessions"]
                        health.append(AgentHookHealth(id: "claude", name: "Claude Code", state: .connected, details: details))
                    }
                case .needsConnection(let details):
                    health.append(AgentHookHealth(
                        id: "claude", name: "Claude Code", state: .couldNotConnect,
                        details: connectionFailureDetails(mutation, fallback: details)
                    ))
                case .invalid(let details):
                    health.append(AgentHookHealth(
                        id: "claude", name: "Claude Code", state: .actionNeeded,
                        details: details
                    ))
                }
            }
        }

        if agentIDs.contains("codex"), disconnected.contains("codex") {
            health.append(disconnectedHealth(
                id: "codex",
                name: "Codex",
                inspection: inspectCodexHooks(
                    cliPath: cliPath, home: home, environment: environment
                ),
                mutationGuidance: mutationGuidance
            ))
        } else if agentIDs.contains("codex") {
            var inspection = inspectCodexHooks(
                cliPath: cliPath, home: home, environment: environment
            )
            var mutation: HelperRunResult?
            if let mutationGuidance {
                let details: [String]
                if case .invalid(let invalidDetails) = inspection {
                    details = invalidDetails + mutationGuidance
                } else {
                    details = mutationGuidance
                }
                health.append(AgentHookHealth(
                    id: "codex", name: "Codex", state: .actionNeeded,
                    details: details
                ))
            } else {
                let preparation = prepareExact(agent: .codex, cliPath: cliPath, home: home, environment: environment)
                mutation = preparation.helper
                inspection = preparation.inspection
                let presentation = AgentExactRefreshCoordinator.presentation(agent: .codex, selectedTarget: preparation.selectedTarget ?? home, helperSucceeded: mutation?.status == 0, finalInspection: preparation.finalInspection, changedVendorBytes: preparation.changedVendorBytes)

                switch inspection {
                case .absent:
                    health.append(AgentHookHealth(
                        id: "codex", name: "Codex", state: .couldNotConnect,
                        details: connectionFailureDetails(
                            mutation,
                            fallback: ["Snoozy could not add its Codex hooks."]
                        )
                    ))
                case .healthy:
                    if !presentation.isConnected {
                        health.append(AgentHookHealth(
                            id: "codex", name: "Codex", state: .couldNotConnect,
                            details: connectionFailureDetails(mutation, fallback: ["Snoozy could not prepare its Codex connection."])
                        ))
                    } else {
                    if presentation.changedVendorBytes { changedAgents.append("Codex") }
                    let hooksURL = presentation.trustTarget!
                    let trust = LiveCodexHookTrustInspection.inspect(
                        executableURL: codexExecutable,
                        hooksURL: hooksURL,
                        cwd: home,
                        appVersion: appVersion
                    )
                    let policy = AgentConnectionPolicy.state(
                        configuration: .healthy,
                        codexTrust: trust
                    )
                    switch policy {
                    case .connected:
                        let details = ["Local CLI and Codex app sessions"]
                        health.append(AgentHookHealth(
                            id: "codex", name: "Codex", state: .connected,
                            details: details
                        ))
                    case .actionNeeded:
                        health.append(AgentHookHealth(
                            id: "codex", name: "Codex", state: .actionNeeded,
                            details: [
                                "In Codex, type /hooks and approve Snoozy.",
                                "Then restart Codex sessions that were already open.",
                            ]
                        ))
                    case .couldNotConnect:
                        health.append(AgentHookHealth(
                            id: "codex", name: "Codex", state: .couldNotConnect,
                            details: [
                                "Snoozy added its hooks but couldn’t verify Codex approval.",
                                "Open Codex, then try again.",
                            ]
                        ))
                    case .connecting:
                        health.append(AgentHookHealth(
                            id: "codex", name: "Codex", state: .connecting,
                            details: []
                        ))
                    }
                    }
                case .needsConnection(let details):
                    health.append(AgentHookHealth(
                        id: "codex", name: "Codex", state: .couldNotConnect,
                        details: connectionFailureDetails(mutation, fallback: details)
                    ))
                case .invalid(let details):
                    health.append(AgentHookHealth(
                        id: "codex", name: "Codex", state: .actionNeeded,
                        details: details
                    ))
                }
            }
        }

        for agent in [AgentID.opencode, .copilot, .pi, .cursor, .gemini, .qwen, .kimi] where agentIDs.contains(agent.rawValue) {
            if disconnected.contains(agent.rawValue) {
                health.append(AgentHookHealth(id: agent.rawValue, name: agent.displayName, state: .actionNeeded, details: ["Disconnected. Choose Connect to use this agent with Snoozy."], disposition: .intentionallyDisconnected))
                continue
            }
            if mutationGuidance != nil {
                health.append(AgentHookHealth(id: agent.rawValue, name: agent.displayName, state: .actionNeeded, details: mutationGuidance!))
                continue
            }
            let preparation = prepareExact(agent: agent, cliPath: cliPath, home: home, environment: environment)
            let mutation = preparation.helper
            let presentation = AgentExactRefreshCoordinator.presentation(agent: agent, selectedTarget: preparation.selectedTarget ?? home, helperSucceeded: mutation.status == 0, finalInspection: preparation.finalInspection, changedVendorBytes: preparation.changedVendorBytes)
            if presentation.isConnected {
                if presentation.changedVendorBytes { changedAgents.append(agent.displayName) }
                health.append(AgentHookHealth(id: agent.rawValue, name: agent.displayName, state: .connected, details: []))
            } else {
                health.append(AgentHookHealth(id: agent.rawValue, name: agent.displayName, state: .couldNotConnect, details: connectionFailureDetails(mutation, fallback: ["Snoozy could not prepare its \(agent.displayName) connection."])))
            }
        }

        return AgentConnectionRefresh(
            health: health,
            changedAgents: changedAgents
        )
    }

    private nonisolated static func disconnectFailureMessage(
        _ results: [AgentHelperOperationResult]
    ) -> String {
        let names = results.map {
            AgentID(rawValue: $0.agentID)?.displayName ?? $0.agentID
        }.joined(separator: " and ")
        let firstDetail = results.lazy.map {
            $0.output.trimmingCharacters(in: .whitespacesAndNewlines)
        }.first { !$0.isEmpty }
        return firstDetail ?? "Couldn’t disconnect \(names). Choose Disconnect again."
    }

    private nonisolated static func connectionFailureDetails(
        _ mutation: HelperRunResult?,
        fallback: [String]
    ) -> [String] {
        guard let mutation else { return fallback }
        let message = mutation.output.trimmingCharacters(in: .whitespacesAndNewlines)
        return message.isEmpty ? fallback : [message]
    }

    private nonisolated static func persistedDouble(
        _ defaults: UserDefaults,
        key: String,
        allowed: ClosedRange<Double>,
        fallback: Double
    ) -> Double {
        guard let value = defaults.object(forKey: key) as? Double,
              value.isFinite,
              allowed.contains(value)
        else { return fallback }
        return value
    }

    private nonisolated static func persistedBool(
        _ defaults: UserDefaults,
        key: String,
        fallback: Bool
    ) -> Bool {
        defaults.object(forKey: key) == nil ? fallback : defaults.bool(forKey: key)
    }

    private nonisolated static func loadSessionTrackingSuppressions(
        from defaults: UserDefaults
    ) -> [SessionTrackingSuppression] {
        guard let data = defaults.data(forKey: Keys.sessionTrackingSuppressions),
              let decoded = try? JSONDecoder().decode(
                  [SessionTrackingSuppression].self,
                  from: data
              )
        else { return [] }
        return decoded
    }

    private func saveSessionTrackingSuppressions() {
        if sessionTrackingSuppressions.isEmpty {
            defaults.removeObject(forKey: Keys.sessionTrackingSuppressions)
            return
        }
        guard let data = try? JSONEncoder().encode(sessionTrackingSuppressions) else {
            return
        }
        defaults.set(data, forKey: Keys.sessionTrackingSuppressions)
    }

    private nonisolated static func hookReportDetails(_ report: HookInstallReport) -> [String] {
        var details: [String] = []
        func append(_ label: String, _ events: Set<String>) {
            guard !events.isEmpty else { return }
            details.append("\(label): \(events.sorted().joined(separator: ", "))")
        }
        append("Missing", report.missing)
        append("Stale path", report.stale)
        append("Duplicated", report.duplicated)
        append("Retired", report.orphaned)
        return details
    }

    private func pollOnce() async {
        let storage = storage
        let clamshellMonitor = clamshellMonitor
        let activeDisplayMonitor = activeDisplayMonitor
        let read = await Task.detached(priority: .utility) {
            let sessions = MenuSessionSnapshot.read(
                loadRecords: { CopilotCancellation.reconcile(storage.loadAll()) },
                ttl: 12 * 3_600
            )
            let holdStorage = HoldStorage()
            let holds = holdStorage.loadLive()
            let snapshot = LetItBrewSnapshot(
                sessions: sessions.sessions,
                holds: holds,
                holdResults: holdStorage.loadResults(),
                power: IOKitPowerSource().current(),
                clamshell: clamshellMonitor.currentClamshellState(),
                displays: activeDisplayMonitor.currentDisplayTopology(),
                agentChildren: AgentChildProcesses().current(
                    of: RunningApprovals.agentsToRead(sessions.sessions)
                ) ?? [],
                now: sessions.now
            )
            return (snapshot: snapshot, startedAt: sessions.readStartedAt)
        }.value
        guard MenuSnapshotOrderPolicy.shouldApply(
            candidateObservedAt: read.startedAt,
            latestAppliedAt: latestAppliedSnapshotAt
        ) else { return }
        latestAppliedSnapshotAt = read.startedAt
        apply(read.snapshot)
        let holdStorage = HoldStorage()
        read.snapshot.holdResults.forEach(holdStorage.removeResult)
    }

    private func runDaemonRecovery(trigger: DaemonRecoveryTrigger) {
        guard !isDesignPreview else { return }
        guard let trigger = daemonRecoveryRequests.request(
            trigger,
            whileRunning: daemonRecoveryTask != nil
        ) else { return }

        let context: DaemonRecoveryContext
        do {
            context = try LiveDaemonRecoveryContext.make(
                closedLidEnabled: keepWorkingWithLidClosed,
                holdRefused: daemonRefusedHold
            )
        } catch {
            applyDaemonRecoveryState(.ineligible(message: error.localizedDescription))
            return
        }

        daemonRecoveryGeneration &+= 1
        let generation = daemonRecoveryGeneration
        daemonConnection?.invalidate()
        daemonConnection = nil
        daemonAvailable = false
        daemonReconnectGrace.recoveryStarted()
        daemonHandshakeInFlight = false
        daemonHoldRequestState.replaceConnection()
        settleLowPowerOwnershipIfItMayHaveChanged()
        lowPowerRequestState.replaceConnection()
        updateHoldOwnership()

        let persistence = daemonRecoveryPersistence
        let coordinator = DaemonRecoveryCoordinator(
            handshakeChecker: LiveDaemonHandshakeChecker(
                retainsHealthyConnection: context.holdRefused
            ),
            serviceController: LiveDaemonServiceController(),
            persistence: persistence,
            stateObserver: { [weak self] state in
                Task { @MainActor in
                    guard let self,
                          self.daemonRecoveryGeneration == generation,
                          !self.daemonRecoveryRequests.runningIsSuperseded
                    else { return }
                    self.applyDaemonRecoveryState(state, trigger: trigger)
                }
            }
        )

        daemonRecoveryTask = Task { [weak self] in
            let finalState = await coordinator.run(
                context: context,
                trigger: trigger
            )
            guard let self,
                  self.daemonRecoveryGeneration == generation
            else { return }
            self.daemonRecoveryTask = nil
            if let next = self.daemonRecoveryRequests.next(),
               !self.uninstallInProgress,
               !self.updateBlocksOtherActions,
               !self.automaticUpdateInProgress {
                self.runDaemonRecovery(trigger: next)
                return
            }
            self.applyDaemonRecoveryState(finalState, trigger: trigger)
            if finalState == .ready {
                self.connectToDaemon()
            }
        }
    }

    private func applyDaemonRecoveryState(_ state: DaemonRecoveryState) {
        daemonRecoveryState = state
    }

    private func applyDaemonRecoveryState(
        _ state: DaemonRecoveryState,
        trigger: DaemonRecoveryTrigger
    ) {
        applyDaemonRecoveryState(DaemonApprovalContinuity.shown(
            previous: daemonRecoveryState,
            next: state,
            trigger: trigger
        ))
    }

    private func apply(_ snapshot: LetItBrewSnapshot) {
        latestSnapshot = snapshot
        applySnapshot(snapshot, connectedAgentIDs: connectedAgentIDs)
        publishIfChanged(\.hasLoadedSessionSnapshot, true)
    }

    private func publishIfChanged<Value: Equatable>(
        _ keyPath: ReferenceWritableKeyPath<LetItBrewAppModel, Value>,
        _ value: Value
    ) {
        if self[keyPath: keyPath] != value { self[keyPath: keyPath] = value }
    }

    private func applySnapshot(
        _ snapshot: LetItBrewSnapshot,
        connectedAgentIDs: Set<String>
    ) {
        let visible = AgentSessionVisibilityPolicy.visibleSessions(
            from: snapshot.sessions,
            connectedAgentIDs: connectedAgentIDs
        )
        let tracking = SessionTrackingPolicy.applying(sessionTrackingSuppressions, to: visible)
        if tracking.suppressions != sessionTrackingSuppressions {
            sessionTrackingSuppressions = tracking.suppressions
            saveSessionTrackingSuppressions()
        }
        applyVisibleSnapshot(LetItBrewSnapshot(
            sessions: tracking.sessions,
            holds: snapshot.holds,
            holdResults: snapshot.holdResults,
            hiddenSessionIDs: Set(snapshot.sessions.map(\.id))
                .subtracting(tracking.sessions.map(\.id)),
            power: snapshot.power,
            clamshell: snapshot.clamshell,
            displays: snapshot.displays,
            agentChildren: snapshot.agentChildren,
            now: snapshot.now
        ))
    }

    private func reapplyLatestSnapshot(connectedAgentIDs: Set<String>) {
        guard let latestSnapshot else {
            refreshNow()
            return
        }
        applySnapshot(latestSnapshot, connectedAgentIDs: connectedAgentIDs)
    }

    private func reapplyLatestSnapshot() {
        reapplyLatestSnapshot(connectedAgentIDs: connectedAgentIDs)
    }

    private func applyVisibleSnapshot(_ snapshot: LetItBrewSnapshot) {
        var settings = LetItBrewCore.Settings()
        settings.batteryFloor = Int(batteryFloor.rounded())
        settings.onlyWhileConnectedToPower = onlyWhileConnectedToPower
        settings.respectLowPowerMode = respectLowPowerMode
        settings.allowDisplaysToSleep = allowDisplaysToSleep
        settings.lidClosedFollowsSession = keepWorkingWithLidClosed
        publishIfChanged(\.currentPower, snapshot.power)
        let liveSessions = SessionStore.excludingExitedAgents(snapshot.sessions)
        let runningApprovals = RunningApprovals.observing(
            liveSessions, children: snapshot.agentChildren, now: snapshot.now
        )

        let familyEdges = MonitoringLease.latestEdges(liveSessions)
        let inputs = liveSessions.map {
            Self.menuInput(
                $0,
                runningApprovals: runningApprovals,
                now: snapshot.now,
                familyEdges: familyEdges,
                monitoringHoldLimit: settings.monitoringHoldLimit
            )
        }
        let nextSessions = MenuSessionPresentationPolicy.rows(
            from: inputs, now: snapshot.now, previousIDs: sessionOrder
        )
        let nextIdleSessions = MenuSessionPresentationPolicy.idleRows(
            from: inputs, now: snapshot.now, previousIDs: sessionOrder
        )
        sessionOrder = MenuSessionPresentationPolicy
            .ordered(nextSessions + nextIdleSessions, previousIDs: sessionOrder)
            .map(\.id)
        publishIfChanged(\.sessionGroups, MenuRepositoryPresentationPolicy.groups(
            from: nextSessions.filter { !$0.isWaiting },
            previousIDs: sessionGroups.map(\.id)
        ))
        publishIfChanged(\.idleSessions, nextIdleSessions)
        publishIfChanged(\.sessions, nextSessions)
        publishIfChanged(\.holdRows, MenuHoldPresentationPolicy.rows(from: snapshot.holds, now: snapshot.now))
        pauseController.expireManualSession(at: snapshot.now)
        let manualSessionDemands = pauseController.manualSessionDemand(at: snapshot.now)
            .map { [$0] } ?? []

        let decision = decide(
            sessions: liveSessions,
            demands: snapshot.holds.map(KeepAwakeDemand.hold) + manualSessionDemands,
            now: snapshot.now,
            settings: settings,
            power: snapshot.power,
            runningApprovals: runningApprovals,
            lowPowerModeOwnedByLetItBrew: ownsLowPowerMode(
                at: snapshot.now,
                onBattery: snapshot.power.onBattery
            )
        )
        let intent = pauseController.resolve(
            systemHold: decision.holdSystem,
            lidClosedHold: decision.holdLidClosed,
            displayHold: decision.holdDisplay
        )

        if daemonHoldRequestState.expireRequestIfTimedOut(
            at: snapshot.now,
            timeout: 2
        ) {
            markDaemonUnavailable(
                "The closed-lid service did not confirm the sleep-hold change in time."
            )
        }

        let isKeepingAwake = intent.system
            || (intent.lidClosed && daemonHoldRequestState.confirmedHold == true)
        let alerts = evaluateAlerts(
            liveSessions,
            runningApprovals: runningApprovals,
            familyEdges: familyEdges,
            monitoringHoldLimit: settings.monitoringHoldLimit,
            snapshot: snapshot,
            machine: AlertMachineState(
                held: isKeepingAwake,
                holdWanted: !isPaused && !decision.wantedBy.isEmpty,
                releasedBy: decision.releasedBy,
                lidClosed: snapshot.clamshell == .closed,
                networkReachable: readsLiveState ? networkReachability.isReachable : nil
            )
        )
        if !alerts.isEmpty { alertDelivery.deliver(alerts) }
        let phoneSends = alerts.isEmpty || !readsLiveState ? nil : phoneAlerts.deliver(alerts)
        let hold = phoneAlertHoldGrace.hold(
            wanted: .init(system: intent.system, lidClosed: intent.lidClosed),
            applied: .init(system: requestedSystemHold, lidClosed: requestedLidHold),
            sendingToPhone: phoneSends != nil,
            now: snapshot.now
        )
        if let phoneSends { awaitPhoneSends(phoneSends) }
        requestedSystemHold = hold.system
        requestedLidHold = hold.lidClosed

        evaluateLidCloseDisplaySleep(snapshot: snapshot)

        let systemSettled = powerAssertion.setSystemHold(
            hold.system,
            reason: "Snoozy: \(decision.reason)"
        )
        let displaySettled = powerAssertion.setDisplayHold(
            intent.display,
            reason: "Snoozy: \(decision.reason)"
        )
        synchronizeDaemonHold()
        updateLowPowerRequest(snapshot: snapshot)
        updateHoldReleaseFailure(
            systemReleased: hold.system || systemSettled,
            displayReleased: intent.display || displaySettled
        )
        updateHoldOwnership(now: snapshot.now)

        if daemonAvailable,
           snapshot.now >= nextDaemonHealthCheck,
           !daemonHoldRequestState.isInFlight {
            synchronizeDaemonHold(force: true)
        }

        if daemonWasHealthyThisRun,
           !daemonAvailable,
           Date().timeIntervalSince(lastDaemonAttempt) >= 5,
           !daemonHandshakeInFlight,
           daemonRecoveryTask == nil {
            connectToDaemon()
        }

        if keepWorkingWithLidClosed,
           !daemonWasHealthyThisRun,
           !daemonAvailable,
           DaemonApprovalContinuity.awaitsRecheck(daemonRecoveryState),
           Date().timeIntervalSince(lastDaemonRecheck) >= 5 {
            lastDaemonRecheck = Date()
            refreshBackgroundHelper(trigger: .recheck)
        }

        let releaseConstraint: MenuHeaderCopy.ReleaseConstraint? = if !decision.wantedBy.isEmpty {
            if !snapshot.power.trusted {
                .powerUnavailable
            } else if settings.onlyWhileConnectedToPower,
                      snapshot.power.onBattery {
                .connectedPowerOnly
            } else if snapshot.power.onBattery,
                      snapshot.power.batteryPercent <= settings.batteryFloor {
                .battery(percent: snapshot.power.batteryPercent)
            } else if settings.respectLowPowerMode,
                      snapshot.power.lowPowerModeEnabled {
                .lowPowerMode
            } else if snapshot.power.thermal == .serious
                        || snapshot.power.thermal == .critical {
                .thermal
            } else {
                nil
            }
        } else {
            nil
        }
        publishIfChanged(\.releaseConstraint, releaseConstraint)
        if isPaused {
            publishIfChanged(\.presentationState, .paused)
        } else if isKeepingAwake {
            publishIfChanged(\.presentationState, .awake)
        } else {
            publishIfChanged(\.presentationState, .idle)
        }
        updateKeepAwakePresentation(
            now: snapshot.now,
            isKeepingAwake: isKeepingAwake,
            isHeldBack: !decision.holdSystem && decision.wantedBy.manualSessions > 0
        )
        publishIfChanged(\.reason, MenuHeaderCopy.resolve(
            isPaused: isPaused,
            isKeepingAwake: isKeepingAwake,
            releaseConstraint: releaseConstraint,
            isWaitingForYou: sessions.contains(where: \.isWaiting)
        ))
        let waitingCount = sessions.count(where: \.isWaiting)
        publishIfChanged(\.mood, SnoozyMood.resolve(
            isPaused: isPaused,
            isKeepingAwake: isKeepingAwake,
            isWaitingForYou: waitingCount > 0
        ))
        publishIfChanged(\.menuBarToolTip, MenuBarToolTipCopy.resolve(
            mood: mood,
            workingCount: sessions.count(where: \.isWorking),
            waitingCount: waitingCount,
            isKeepingAwake: isKeepingAwake,
            idleReason: reason
        ))

    }

    private func updateKeepAwakePresentation(
        now: Date,
        isKeepingAwake: Bool,
        isHeldBack: Bool
    ) {
        let formatTime: (Date) -> String = { $0.formatted(date: .omitted, time: .shortened) }
        let session = pauseController.manualSession
        let now = max(now, session?.startedAt ?? now)
        publishIfChanged(\.keepAwakeRow, session.map {
            MenuKeepAwakePresentationPolicy.running(
                $0, now: now, isHeldBack: isHeldBack, formatTime: formatTime
            )
        })
        publishIfChanged(\.manualSessionHeaderDetail, MenuKeepAwakePresentationPolicy.headerDetail(
            session: session,
            isKeepingAwake: isKeepingAwake,
            isHeldBack: isHeldBack,
            rows: sessions,
            holdCount: holdRows.count,
            now: now,
            formatTime: formatTime
        ))
    }

    private func evaluateLidCloseDisplaySleep(snapshot: LetItBrewSnapshot) {
        let action = lidCloseDisplaySleepCoordinator.evaluate(
            clamshell: snapshot.clamshell,
            displays: snapshot.displays,
            letitbrewOwnsOrNeedsLidHold: requestedLidHold && daemonAvailable
        )
        guard action == .sleepDisplays, !lidCloseDisplaySleepInProgress else { return }

        Self.logger.notice("Observed an eligible closed-lid display transition; requesting display sleep.")
        lidCloseDisplaySleepInProgress = true
        let executor = displaySleepExecutor
        Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) {
                executor.perform(action)
            }.value
            guard let self else { return }
            self.lidCloseDisplaySleepInProgress = false
            switch result {
            case .succeeded:
                Self.logger.notice("Display sleep request succeeded.")
                self.lidCloseDisplaySleepMessage = nil
            case .failed(let message):
                Self.logger.error("Display sleep request failed: \(message, privacy: .public)")
                self.lidCloseDisplaySleepMessage = "Could not sleep displays for closed-lid work: \(message)"
            case nil:
                break
            }
        }
    }

    private func connectToDaemon() {
        guard !daemonHandshakeInFlight else { return }
        lastDaemonAttempt = Date()
        daemonHandshakeInFlight = true
        do {
            let connection = try DaemonConnection()
            daemonConnection = connection
            connection.connect { [weak self, weak connection] result in
                Task { @MainActor in
                    guard let self, self.daemonConnection === connection else { return }
                    self.daemonHandshakeInFlight = false
                    switch result {
                    case .success:
                        self.daemonWasHealthyThisRun = true
                        self.daemonAvailable = true
                        self.daemonReconnectGrace.connected()
                        self.applyDaemonRecoveryState(.ready)
                        self.nextDaemonHealthCheck = .distantPast
                        self.synchronizeDaemonHold()
                    case .failure(let error):
                        self.markDaemonUnavailable(error.localizedDescription)
                    }
                }
            }
        } catch {
            daemonHandshakeInFlight = false
            markDaemonUnavailable(error.localizedDescription)
        }
    }

    private func synchronizeDaemonHold(force: Bool = false) {
        guard daemonAvailable,
              !daemonHoldRequestState.isInFlight,
              force || daemonHoldRequestState.confirmedHold != requestedLidHold,
              let connection = daemonConnection
        else { return }

        let desired = requestedLidHold
        guard let request = daemonHoldRequestState.beginRequest(
            desiredHold: desired,
            at: Date()
        ) else { return }
        connection.setLidClosedHold(desired) { [weak self, weak connection] result in
            Task { @MainActor in
                let succeeded: Bool
                switch result {
                case .success:
                    succeeded = true
                case .failure:
                    succeeded = false
                }
                guard let self,
                      self.daemonHoldRequestState.complete(
                        request,
                        succeeded: succeeded
                      ),
                      self.daemonConnection === connection
                else { return }
                switch result {
                case .success:
                    self.daemonRefusedHold = false
                    self.daemonReconnectGrace.holdSyncConfirmed()
                    self.nextDaemonHealthCheck = Date().addingTimeInterval(desired ? 5 : 15)
                    self.updateHoldOwnership()
                    if self.requestedLidHold != desired {
                        self.synchronizeDaemonHold()
                    }
                    if !desired, self.isPaused {
                        let systemReleased = self.powerAssertion.setSystemHold(
                            false,
                            reason: "Released by user"
                        )
                        let displayReleased = self.powerAssertion.setDisplayHold(
                            false,
                            reason: "Released by user"
                        )
                        self.updateHoldReleaseFailure(
                            systemReleased: systemReleased,
                            displayReleased: displayReleased
                        )
                    }
                case .failure(let error):
                    if case DaemonConnectionFailure.holdRefused = error {
                        self.daemonRefusedHold = true
                    }
                    self.markDaemonUnavailable(error.localizedDescription)
                }
            }
        }
    }

    private func ownsLowPowerMode(at now: Date, onBattery: Bool) -> Bool {
        if lowPowerRequestState.confirmedHold == true {
            return !personalLowPowerSources.contains(onBattery ? .battery : .charger)
        }
        return lowPowerRequestState.isInFlight || now < lowPowerOwnershipSettlesAt
    }

    private func settleLowPowerOwnershipIfItMayHaveChanged() {
        guard lowPowerRequestState.confirmedHold == true || lowPowerRequestState.isInFlight
        else { return }
        lowPowerOwnershipSettlesAt = Date().addingTimeInterval(3)
    }

    private func updateLowPowerRequest(snapshot: LetItBrewSnapshot) {
        let now = snapshot.now
        requestedLowPowerHold = useLowPowerModeWithLidClosed
            && requestedLidHold
            && daemonHoldRequestState.confirmedHold == true
            && snapshot.clamshell == .closed
            && snapshot.displays == .noExternalDisplay
        if !requestedLowPowerHold {
            lowPowerSwitchRefused = false
        }
        if lowPowerRequestState.expireRequestIfTimedOut(at: now, timeout: 5) {
            Self.logger.error("The closed-lid service did not confirm the Low Power Mode change in time.")
        }
        synchronizeLowPowerHold(now: now)
    }

    private func synchronizeLowPowerHold(now: Date = Date()) {
        guard daemonAvailable,
              !lowPowerRequestState.isInFlight,
              let connection = daemonConnection
        else { return }

        let desired = requestedLowPowerHold
        if desired {
            guard lowPowerRequestState.confirmedHold != true, !lowPowerSwitchRefused else { return }
        } else {
            guard lowPowerRequestState.confirmedHold == true
                    || lowPowerRequestState.releaseConfirmationRequired,
                  now >= nextLowPowerReleaseRetry
            else { return }
        }
        guard let request = lowPowerRequestState.beginRequest(
            desiredHold: desired,
            at: now
        ) else { return }
        connection.setLowPowerModeHold(desired) { [weak self, weak connection] result in
            Task { @MainActor in
                let succeeded: Bool
                switch result {
                case .success:
                    succeeded = true
                case .failure:
                    succeeded = false
                }
                guard let self,
                      self.lowPowerRequestState.complete(request, succeeded: succeeded),
                      self.daemonConnection === connection
                else { return }
                self.lowPowerOwnershipSettlesAt = Date().addingTimeInterval(3)
                switch result {
                case .success(let personalSources):
                    self.lowPowerModeMessage = nil
                    self.personalLowPowerSources = desired ? personalSources : []
                    if self.requestedLowPowerHold != desired {
                        self.synchronizeLowPowerHold()
                    }
                case .failure(let error):
                    Self.logger.error("Low Power Mode change failed: \(error.localizedDescription, privacy: .public)")
                    if desired {
                        self.lowPowerSwitchRefused = true
                        self.lowPowerModeMessage = "Could not switch to Low Power Mode: \(error.localizedDescription)"
                    } else {
                        self.nextLowPowerReleaseRetry = Date().addingTimeInterval(30)
                        self.lowPowerModeMessage = "Could not restore your energy mode: \(error.localizedDescription)"
                    }
                }
            }
        }
    }

    private func markDaemonUnavailable(_ message: String) {
        if daemonAvailable {
            daemonReconnectGrace.connectionLost()
        } else {
            daemonReconnectGrace.connectFailed()
        }
        daemonAvailable = false
        applyDaemonRecoveryState(.retryableFailure(.handshakeFailed(
            message: message
        )))
        daemonHandshakeInFlight = false
        daemonHoldRequestState.replaceConnection()
        settleLowPowerOwnershipIfItMayHaveChanged()
        lowPowerRequestState.replaceConnection()
        daemonConnection?.invalidate()
        daemonConnection = nil
        if isPaused {
            let systemReleased = powerAssertion.setSystemHold(false, reason: "Released by user")
            let displayReleased = powerAssertion.setDisplayHold(false, reason: "Released by user")
            updateHoldReleaseFailure(
                systemReleased: systemReleased,
                displayReleased: displayReleased
            )
        }
        updateHoldOwnership()
    }

    private func updateHoldReleaseFailure(
        systemReleased: Bool,
        displayReleased: Bool
    ) {
        let daemonReleaseUnconfirmed = !requestedLidHold
            && !daemonHoldRequestState.isInFlight
            && daemonHoldRequestState.releaseConfirmationRequired
            && !daemonHoldRequestState.isReleaseConfirmed
        publishIfChanged(\.holdReleaseFailure, !systemReleased || !displayReleased || daemonReleaseUnconfirmed
            ? "Snoozy could not confirm that every sleep hold was released. Try again or quit Snoozy."
            : nil)
    }

    func quiesceAutomaticUpdate() async {
        guard let task = automaticUpdateTask else { return }
        automaticUpdateTask = nil
        task.cancel()
        await task.value
    }

    func cleanQuit() {
        phoneAlertHoldGrace.end()
        requestedSystemHold = false
        requestedLidHold = false
        powerAssertion.setSystemHold(false, reason: "Snoozy quit")
        powerAssertion.setDisplayHold(false, reason: "Snoozy quit")
        synchronizeDaemonHold()
        updateHoldOwnership()
        Task { [weak self] in
            guard let self else { return }
            await self.waitForDaemonHoldRequest()
            self.daemonConnection?.invalidate()
            self.daemonConnection = nil
            self.updateHoldOwnership()
            DispatchQueue.main.async {
                NSApp.terminate(nil)
            }
        }
    }

    private func updateHoldOwnership(now: Date = Date()) {
        publishIfChanged(\.ownsHold, requestedSystemHold
            || (requestedLidHold && daemonHoldRequestState.confirmedHold == true))
        awakeStretch.record(holding: requestedSystemHold, at: now)
        if awakeSince != awakeStretch.currentStart { awakeSince = awakeStretch.currentStart }
        if lastStretch != awakeStretch.lastStretch { lastStretch = awakeStretch.lastStretch }
    }

    private func evaluateAlerts(
        _ liveSessions: [SessionRecord],
        runningApprovals: RunningApprovals,
        familyEdges: [String: Date],
        monitoringHoldLimit: TimeInterval,
        snapshot: LetItBrewSnapshot,
        machine: AlertMachineState
    ) -> [Alert] {
        let observations = liveSessions.map { record in
            let state = MenuSessionState.resolve(
                record,
                runningApprovals: runningApprovals,
                now: snapshot.now,
                familyEdges: familyEdges,
                monitoringHoldLimit: monitoringHoldLimit
            )
            let wait: AlertWaitKind? = switch state {
            case .waitingForApproval: .approval
            case .waitingForAnswer: .answer
            default: nil
            }
            let isSubagent = HookRecordID(encoded: record.id)?.childID != nil
            return AlertSessionObservation(
                id: record.id,
                agent: record.tool,
                project: record.repoName,
                wait: wait,
                working: !isSubagent && (state == .working || state == .monitoring),
                idle: state == .idle,
                stateChangedAt: record.stateChangedAt ?? record.updatedAt,
                agentPID: record.pid
            )
        }
        let hidden = snapshot.hiddenSessionIDs.sorted().map {
            AlertSessionObservation(id: $0, agent: "", project: "", wait: nil,
                                    stateChangedAt: snapshot.now, agentPID: nil)
        }
        var current = AlertSnapshot(
            observedAt: snapshot.now,
            sessions: observations + hidden,
            holds: snapshot.holds.map(AlertHold.init),
            endedHolds: snapshot.holdResults.map {
                AlertHoldResult(hold: AlertHold($0.hold), endedAt: $0.endedAt, exitStatus: $0.exitStatus)
            },
            machine: machine,
            previous: previousAlertSnapshot
        )
        let settings = AlertSettings(
            desktopAlerts: desktopAlerts,
            needsYou: needsYouAlerts,
            finished: finishedAlerts,
            stoppedForPower: stoppedForPowerAlerts,
            wifiDropped: wifiDroppedAlerts,
            hideProjectNames: hideProjectNamesInAlerts,
            phoneAlerts: phoneAlerts.isWorking,
            alwaysSendToPhone: phoneAlerts.alwaysSendToPhone
        )
        let alerts = AlertPolicy.alerts(
            previous: previousAlertSnapshot,
            current: &current,
            presence: readsLiveState
                ? AlertPresenceReader.current(
                    lidClosed: snapshot.clamshell == .closed,
                    externalDisplay: snapshot.displays == .externalDisplayActive
                )
                : AlertPresence(lidClosed: false, screenLocked: false, secondsSinceLastInput: 0),
            settings: settings
        )
        previousAlertSnapshot = current
        return alerts
    }

    private func awaitPhoneSends(_ sends: Task<Void, Never>) {
        guard phoneAlertHoldGrace.isKeeping else { return }
        let generation = phoneAlertHoldGrace.generation
        if generation != phoneAlertGraceSends.generation {
            phoneAlertGraceSends = (generation, [])
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(PhoneAlertHoldGrace.limit))
                guard let self else { return }
                if self.phoneAlertGraceSends.generation == generation {
                    self.phoneAlertGraceSends.tasks.forEach { $0.cancel() }
                }
                self.applyGraceRelease(self.phoneAlertHoldGrace.expire(generation: generation))
            }
        }
        phoneAlertGraceSends.tasks.append(sends)
        Task { [weak self] in
            await sends.value
            guard let self else { return }
            self.applyGraceRelease(self.phoneAlertHoldGrace.sendSettled(generation: generation))
        }
    }

    private func applyGraceRelease(_ hold: PhoneAlertHoldGrace.Hold?) {
        guard let hold else { return }
        if requestedSystemHold, !hold.system {
            requestedSystemHold = false
            let released = powerAssertion.setSystemHold(
                false,
                reason: "Snoozy: phone alerts sent"
            )
            updateHoldReleaseFailure(systemReleased: released, displayReleased: true)
        }
        if requestedLidHold, !hold.lidClosed {
            requestedLidHold = false
            synchronizeDaemonHold()
        }
        updateHoldOwnership()
        refreshNow()
    }

    private static func menuInput(
        _ record: SessionRecord,
        runningApprovals: RunningApprovals,
        now: Date,
        familyEdges: [String: Date],
        monitoringHoldLimit: TimeInterval
    ) -> SessionMenuInput {
        let state = MenuSessionState.resolve(
            record,
            runningApprovals: runningApprovals,
            now: now,
            familyEdges: familyEdges,
            monitoringHoldLimit: monitoringHoldLimit
        )
        return SessionMenuInput(
            id: record.id,
            tool: record.tool,
            project: record.repoName,
            repositoryPath: record.repositoryID,
            state: state,
            activeWorkingTime: record.activeWorkingTime(at: now),
            updatedAt: record.updatedAt,
            agentPID: record.pid,
            waitingSince: record.state == .waiting ? record.stateChangedAt ?? record.updatedAt : nil
        )
    }
}

extension LetItBrewAppModel {
    static func preview(
        sessions: [SessionRecord],
        holds: [HoldRecord] = [],
        power: PowerState = PowerState(onBattery: false, batteryPercent: 100, thermal: .nominal),
        updateState: OneClickUpdateState = .idle,
        now: Date = Date()
    ) -> LetItBrewAppModel {
        let defaults = UserDefaults(suiteName: "LetItBrewPreview-\(UUID().uuidString)")!
        let model = LetItBrewAppModel(
            defaults: defaults,
            powerAssertion: PreviewPowerAssertion(),
            startsPolling: false
        )
        model.daemonAvailable = true
        model.applyDaemonRecoveryState(.ready)
        model.updateState = updateState
        model.apply(LetItBrewSnapshot(
            sessions: sessions,
            holds: holds,
            power: power,
            clamshell: .open,
            displays: .noExternalDisplay,
            agentChildren: [],
            now: now
        ))
        return model
    }
}

#if DEBUG
extension LetItBrewAppModel {
    func configureDesignPreview(
        awakeSince: Date?,
        lastStretch: DateInterval?,
        closedLidEnabled: Bool,
        closedLidState: DaemonRecoveryState = .ready,
        connectedAgents: Set<AgentID> = []
    ) {
        isDesignPreview = true
        connectedAgentIDs = Set(connectedAgents.map(\.rawValue))
        agentHooks = agentHooks.map { hook in
            guard connectedAgentIDs.contains(hook.id) else { return hook }
            return AgentHookHealth(id: hook.id, name: hook.name, state: .connected, details: [])
        }
        reapplyLatestSnapshot()
        lastKnownBuiltInNotch = true
        applyHomeDefault(macHasNotch: true)
        keepWorkingWithLidClosed = closedLidEnabled
        applyDaemonRecoveryState(closedLidState)
        self.awakeSince = awakeSince
        self.lastStretch = lastStretch
    }

    func showDesignPreviewUninstallConfirmation() {
        guard isDesignPreview else { return }
        uninstallState = .awaitingConfirmation
    }
}
#endif

private final class PreviewPowerAssertion: PowerAsserting, @unchecked Sendable {
    func setSystemHold(_ on: Bool, reason: String) -> Bool { true }
    func setDisplayHold(_ on: Bool, reason: String) -> Bool { true }
}
