import Foundation
import IOKit.pwr_mgt

public protocol PowerAsserting: AnyObject, Sendable {
    @discardableResult
    func setSystemHold(_ on: Bool, reason: String) -> Bool

    @discardableResult
    func setDisplayHold(_ on: Bool, reason: String) -> Bool
}

private struct AssertionSlot {
    var id: IOPMAssertionID = 0
    var held = false
    var appliedReason = ""
}

public final class IOKitPowerAssertion: PowerAsserting, @unchecked Sendable {
    private let lock = NSLock()
    private var systemSlot = AssertionSlot()
    private var displaySlot = AssertionSlot()

    var assertionID: IOPMAssertionID { systemSlot.id }
    var held: Bool { systemSlot.held }
    var displayAssertionID: IOPMAssertionID { displaySlot.id }
    var displayHeld: Bool { displaySlot.held }

    public init() {}

    @discardableResult
    public func setSystemHold(_ on: Bool, reason: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }

        return Self.setHold(
            on,
            reason: reason,
            assertionType: kIOPMAssertPreventUserIdleSystemSleep as CFString,
            slot: &systemSlot
        )
    }

    @discardableResult
    public func setDisplayHold(_ on: Bool, reason: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }

        return Self.setHold(
            on,
            reason: reason,
            assertionType: kIOPMAssertPreventUserIdleDisplaySleep as CFString,
            slot: &displaySlot
        )
    }

    private static func setHold(
        _ on: Bool,
        reason: String,
        assertionType: CFString,
        slot: inout AssertionSlot
    ) -> Bool {
        if on, !slot.held {
            var newID: IOPMAssertionID = 0
            let status = IOPMAssertionCreateWithName(
                assertionType,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                reason as CFString,
                &newID
            )
            guard status == kIOReturnSuccess else { return false }
            slot.id = newID
            slot.held = true
            slot.appliedReason = reason
        } else if on, slot.held, reason != slot.appliedReason {
            guard IOPMAssertionSetProperty(
                slot.id, kIOPMAssertionNameKey as CFString, reason as CFString
            ) == kIOReturnSuccess else {
                return true
            }
            slot.appliedReason = reason
        } else if !on, slot.held {
            guard IOPMAssertionRelease(slot.id) == kIOReturnSuccess else { return false }
            slot.id = 0
            slot.held = false
            slot.appliedReason = ""
        }
        return slot.held == on
    }

    deinit {
        if systemSlot.held { IOPMAssertionRelease(systemSlot.id) }
        if displaySlot.held { IOPMAssertionRelease(displaySlot.id) }
    }
}
