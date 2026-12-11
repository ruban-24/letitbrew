import Foundation
import LetItBrewCore

public enum DaemonReconciliationResult: Equatable, Sendable {
    case clean
    case clearedAlreadyRestored(priorValue: Bool)
    case restored(priorValue: Bool)
    case blocked(String)

    public var succeeded: Bool {
        switch self {
        case .clean, .clearedAlreadyRestored, .restored: true
        case .blocked: false
        }
    }
}

public enum DaemonHoldResult: Equatable, Sendable {
    case applied
    case failed(String)

    public var reply: (succeeded: Bool, message: String?) {
        switch self {
        case .applied: (true, nil)
        case .failed(let message): (false, message)
        }
    }
}

public enum DaemonLowPowerHoldResult: Equatable, Sendable {
    case applied(personalSources: Set<PowerModeSource>)
    case failed(String)

    public var reply: (succeeded: Bool, message: String?, personalSources: Int) {
        switch self {
        case .applied(let sources):
            (true, nil, PowerModeSource.mask(sources))
        case .failed(let message):
            (false, message, -1)
        }
    }
}

public enum DaemonReconciliationReadiness: Equatable, Sendable {
    case ready
    case blocked(String)

    public var reply: (ready: Bool, message: String?) {
        switch self {
        case .ready: (true, nil)
        case .blocked(let message): (false, message)
        }
    }
}

public enum DaemonUpgradePreparationResult: Equatable, Sendable {
    case ready(baseline: Bool)
    case failed(String)

    public var reply: (succeeded: Bool, message: String?, baseline: Int) {
        switch self {
        case .ready(let baseline): (true, nil, baseline ? 1 : 0)
        case .failed(let message): (false, message, -1)
        }
    }
}

public final class DaemonHoldCoordinator: @unchecked Sendable {
    private let lock = NSLock()
    private let debtStore: DaemonSleepDebtStoring
    private let sleepControl: DaemonSleepSettingControlling
    private let powerModeDebtStore: DaemonPowerModeDebtStoring?
    private let powerModeControl: DaemonPowerModeControlling?
    private let now: () -> Date
    private let pauseBeforeRetry: (TimeInterval) -> Void
    private var holders: Set<UUID> = []
    private var lowPowerHolders: Set<UUID> = []
    private var preparedUpgrade: (baseline: Bool, at: Date)?

    public static let upgradePreparationLease: TimeInterval = 10 * 60
    static let upgradeRestoreAttempts = 3
    static let upgradeRestoreRetryDelay: TimeInterval = 0.5

    public init(
        debtStore: DaemonSleepDebtStoring,
        sleepControl: DaemonSleepSettingControlling,
        powerModeDebtStore: DaemonPowerModeDebtStoring? = nil,
        powerModeControl: DaemonPowerModeControlling? = nil,
        now: @escaping () -> Date = Date.init,
        pauseBeforeRetry: @escaping (TimeInterval) -> Void = { Thread.sleep(forTimeInterval: $0) }
    ) {
        self.debtStore = debtStore
        self.sleepControl = sleepControl
        self.powerModeDebtStore = powerModeDebtStore
        self.powerModeControl = powerModeControl
        self.now = now
        self.pauseBeforeRetry = pauseBeforeRetry
    }

    public var holdCount: Int {
        withLock { holders.count }
    }

    public var lowPowerHoldCount: Int {
        withLock { lowPowerHolders.count }
    }

    public func retryPendingRestoration() {
        withLock {
            guard preparedUpgradeBaseline == nil else { return }
            if holders.isEmpty { _ = reconcileDebt() }
            if lowPowerHolders.isEmpty { _ = reconcilePowerModeDebt() }
        }
    }

    public func startRestoreRetryTimer(
        interval: DispatchTimeInterval = .seconds(5)
    ) -> DispatchSourceTimer {
        let timer = DispatchSource.makeTimerSource(
            queue: DispatchQueue(label: "com.ruban24.snoozy.restore", qos: .utility)
        )
        timer.schedule(deadline: .now() + interval, repeating: interval, leeway: .seconds(1))
        timer.setEventHandler { [self] in retryPendingRestoration() }
        timer.resume()
        return timer
    }

    @discardableResult
    public func reconcilePowerModeAtLaunch() -> DaemonReconciliationResult {
        withLock { reconcilePowerModeDebt() }
    }

    public func setLowPowerMode(
        _ enabled: Bool,
        for connectionID: UUID
    ) -> DaemonLowPowerHoldResult {
        withLock {
            if enabled { return acquireLowPower(for: connectionID) }
            switch releaseLowPower(for: connectionID) {
            case .applied: return .applied(personalSources: [])
            case .failed(let message): return .failed(message)
            }
        }
    }

    @discardableResult
    public func reconcileAtLaunch() -> DaemonReconciliationResult {
        withLock { reconcileDebt() }
    }

    public func reconciliationReadiness() -> DaemonReconciliationReadiness {
        withLock {
            guard holders.isEmpty else { return .ready }
            if lowPowerHolders.isEmpty { _ = reconcilePowerModeDebt() }
            switch reconcileDebt() {
            case .clean, .clearedAlreadyRestored, .restored:
                return .ready
            case .blocked(let message):
                return .blocked(message)
            }
        }
    }

    public func prepareForUpgrade() -> DaemonUpgradePreparationResult {
        withLock {
            if let preparedUpgradeBaseline {
                preparedUpgrade = (preparedUpgradeBaseline, now())
                return .ready(baseline: preparedUpgradeBaseline)
            }
            guard holders.isEmpty else {
                return .failed(
                    "Cannot prepare the closed-lid service upgrade while a client still owns a lid-closed hold."
                )
            }

            switch reconcileDebt() {
            case .clean, .clearedAlreadyRestored, .restored:
                break
            case .blocked(let message):
                return .failed(message)
            }
            for attempt in 0..<Self.upgradeRestoreAttempts {
                if case .blocked = reconcilePowerModeDebt() {
                    if attempt + 1 < Self.upgradeRestoreAttempts {
                        pauseBeforeRetry(Self.upgradeRestoreRetryDelay)
                    }
                    continue
                }
                break
            }

            guard let baseline = sleepControl.readDisabled() else {
                return .failed(
                    "Could not read disablesleep after reconciling the closed-lid service restore record."
                )
            }
            preparedUpgrade = (baseline, now())
            return .ready(baseline: baseline)
        }
    }

    public func setHold(_ enabled: Bool, for connectionID: UUID) -> DaemonHoldResult {
        withLock {
            enabled
                ? acquire(for: connectionID)
                : release(for: connectionID)
        }
    }

    @discardableResult
    public func connectionInvalidated(_ connectionID: UUID) -> DaemonHoldResult {
        setHold(false, for: connectionID)
    }

    private func acquire(for connectionID: UUID) -> DaemonHoldResult {
        guard preparedUpgradeBaseline == nil else {
            return .failed(
                "The closed-lid service is updating and cannot acquire a new hold."
            )
        }
        if holders.contains(connectionID) { return .applied }
        if !holders.isEmpty {
            holders.insert(connectionID)
            return .applied
        }

        let pending = reconcileDebt()
        guard pending.succeeded else {
            if case .blocked(let message) = pending { return .failed(message) }
            return .failed("The previous lid-closed hold could not be reconciled.")
        }

        guard let priorValue = sleepControl.readDisabled() else {
            return .failed("Could not read the current disablesleep value.")
        }

        let debt = DaemonSleepDebt(priorValue: priorValue, setAt: now())
        guard debtStore.save(debt) else {
            return .failed("Could not persist the disablesleep restore record.")
        }

        if !priorValue {
            guard sleepControl.writeDisabled(true), sleepControl.readDisabled() == true else {
                let cleanup = reconcileDebt()
                if !cleanup.succeeded {
                    return .failed(
                        "Could not confirm disablesleep=1; the restore record remains for recovery."
                    )
                }
                return .failed("Could not confirm disablesleep=1.")
            }
        }

        holders.insert(connectionID)
        return .applied
    }

    private func release(for connectionID: UUID) -> DaemonHoldResult {
        _ = releaseLowPower(for: connectionID)
        holders.remove(connectionID)
        guard holders.isEmpty else { return .applied }

        let result = reconcileDebt()
        switch result {
        case .clean, .clearedAlreadyRestored, .restored:
            return .applied
        case .blocked(let message):
            return .failed(message)
        }
    }

    private func acquireLowPower(for connectionID: UUID) -> DaemonLowPowerHoldResult {
        guard preparedUpgradeBaseline == nil else {
            return .failed(
                "The closed-lid service is updating and cannot switch to Low Power Mode."
            )
        }
        guard let powerModeControl, let powerModeDebtStore else {
            return .failed("This closed-lid service cannot change Low Power Mode.")
        }
        guard holders.contains(connectionID) else {
            return .failed("Low Power Mode requires this client's lid-closed hold.")
        }
        if !lowPowerHolders.isEmpty {
            guard case .valid(let debt) = powerModeDebtStore.load() else {
                return .failed("The energy mode restore record is missing for an active switch.")
            }
            lowPowerHolders.insert(connectionID)
            return .applied(personalSources: Self.personalSources(debt.prior))
        }

        if case .blocked(let message) = reconcilePowerModeDebt() {
            return .failed(message)
        }
        guard let prior = powerModeControl.readPowerModes() else {
            return .failed("Could not read the current energy mode.")
        }
        guard !prior.sources.isEmpty else {
            return .failed("This Mac does not report an energy mode Snoozy can switch.")
        }

        let debt = DaemonPowerModeDebt(prior: prior, setAt: now())
        guard powerModeDebtStore.save(debt) else {
            return .failed("Could not persist the energy mode restore record.")
        }

        for source in prior.sources {
            guard let current = prior[source], current.value != PowerModeValue.lowPower else {
                continue
            }
            let target = PowerModeValue(key: current.key, value: PowerModeValue.lowPower)
            guard powerModeControl.writePowerMode(target, for: source) else {
                return failLowPowerAcquisition("Could not switch to Low Power Mode.")
            }
        }
        guard powerModeControl.readPowerModes()?.isLowPowerEverywhere == true else {
            return failLowPowerAcquisition("Could not confirm Low Power Mode.")
        }

        lowPowerHolders.insert(connectionID)
        return .applied(personalSources: Self.personalSources(prior))
    }

    private static func personalSources(_ prior: PowerModeSnapshot) -> Set<PowerModeSource> {
        Set(prior.sources.filter { prior[$0]?.value == PowerModeValue.lowPower })
    }

    private func failLowPowerAcquisition(_ message: String) -> DaemonLowPowerHoldResult {
        if case .blocked = reconcilePowerModeDebt() {
            return .failed("\(message) The energy mode restore record remains for recovery.")
        }
        return .failed(message)
    }

    private func releaseLowPower(for connectionID: UUID) -> DaemonHoldResult {
        lowPowerHolders.remove(connectionID)
        guard lowPowerHolders.isEmpty else { return .applied }
        switch reconcilePowerModeDebt() {
        case .clean, .clearedAlreadyRestored, .restored:
            return .applied
        case .blocked(let message):
            return .failed(message)
        }
    }

    private func reconcilePowerModeDebt() -> DaemonReconciliationResult {
        guard let powerModeDebtStore else { return .clean }
        switch powerModeDebtStore.load() {
        case .none:
            return .clean

        case .unreadable:
            guard powerModeDebtStore.remove() else {
                return .blocked("Could not remove the unreadable energy mode restore record.")
            }
            return .clearedAlreadyRestored(priorValue: false)

        case .valid(let debt):
            guard let powerModeControl,
                  let live = powerModeControl.readPowerModes()
            else {
                return .blocked("Could not read the energy mode while restoring it.")
            }
            var changed = false
            for source in debt.prior.sources {
                guard let prior = debt.prior[source], let current = live[source] else { continue }
                guard current.value != prior.value else { continue }
                let restore = PowerModeValue(key: current.key, value: prior.value)
                guard powerModeControl.writePowerMode(restore, for: source) else {
                    return .blocked(
                        "Could not restore the energy mode; the restore record remains."
                    )
                }
                changed = true
            }
            if changed {
                guard let restored = powerModeControl.readPowerModes(),
                      debt.prior.sources.allSatisfy({ source in
                          live[source] == nil
                              || restored[source]?.value == debt.prior[source]?.value
                      })
                else {
                    return .blocked(
                        "Could not confirm the restored energy mode; the restore record remains."
                    )
                }
            }
            guard debt.prior.sources.allSatisfy({ live[$0] != nil }) else {
                return .blocked(
                    "A recorded power source is missing from the energy mode; the restore record remains."
                )
            }
            guard powerModeDebtStore.remove() else {
                return .blocked(
                    "The energy mode was restored, but its restore record could not be removed."
                )
            }
            return changed
                ? .restored(priorValue: false)
                : .clearedAlreadyRestored(priorValue: false)
        }
    }

    private func reconcileDebt() -> DaemonReconciliationResult {
        switch debtStore.load() {
        case .none:
            return .clean

        case .unreadable:
            guard let live = sleepControl.readDisabled() else {
                return .blocked(
                    "The restore record and current disablesleep value are unreadable."
                )
            }
            guard !live else {
                return .blocked(
                    "The restore record is unreadable while disablesleep=1; refusing to guess ownership."
                )
            }
            guard debtStore.remove() else {
                return .blocked("Could not remove the unreadable restore record.")
            }
            return .clearedAlreadyRestored(priorValue: false)

        case .valid(let debt):
            guard let live = sleepControl.readDisabled() else {
                return .blocked("Could not read disablesleep while reconciling its restore record.")
            }

            if live != debt.priorValue {
                guard sleepControl.writeDisabled(debt.priorValue),
                      sleepControl.readDisabled() == debt.priorValue
                else {
                    return .blocked(
                        "Could not restore disablesleep to \(debt.priorValue ? 1 : 0); the restore record remains."
                    )
                }
                guard debtStore.remove() else {
                    return .blocked(
                        "disablesleep was restored, but its restore record could not be removed."
                    )
                }
                return .restored(priorValue: debt.priorValue)
            }

            guard debtStore.remove() else {
                return .blocked("Could not remove the completed disablesleep restore record.")
            }
            return .clearedAlreadyRestored(priorValue: debt.priorValue)
        }
    }

    private var preparedUpgradeBaseline: Bool? {
        guard let preparedUpgrade else { return nil }
        guard now().timeIntervalSince(preparedUpgrade.at) < Self.upgradePreparationLease else {
            self.preparedUpgrade = nil
            return nil
        }
        return preparedUpgrade.baseline
    }

    private func withLock<T>(_ operation: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return operation()
    }
}
