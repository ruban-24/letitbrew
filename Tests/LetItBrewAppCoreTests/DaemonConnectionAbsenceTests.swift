import Foundation
import Testing
@testable import LetItBrewAppCore

@Test func nsCocoaErrorDomainConnectionInvalidIsAffirmativelyAbsent() {
    #expect(
        DaemonConnectionAbsenceClassifier.classify(
            domain: NSCocoaErrorDomain,
            code: NSXPCConnectionInvalid
        ) == .affirmativelyAbsent
    )
}

@Test func theAbsenceCodeIsExactly4099() {
    #expect(NSXPCConnectionInvalid == 4099)
    #expect(NSCocoaErrorDomain == "NSCocoaErrorDomain")
}

@Test func interruptedConnectionCode4097MustBlock() {
    #expect(
        DaemonConnectionAbsenceClassifier.classify(
            domain: NSCocoaErrorDomain,
            code: NSXPCConnectionInterrupted
        ) == .mustBlock
    )
}

@Test func sameCodeInAnUnrelatedDomainMustBlock() {
    #expect(
        DaemonConnectionAbsenceClassifier.classify(
            domain: "SomeOtherErrorDomain",
            code: NSXPCConnectionInvalid
        ) == .mustBlock
    )
}

@Test func nsCocoaErrorDomainWithAnUnrecognizedCodeMustBlock() {
    #expect(
        DaemonConnectionAbsenceClassifier.classify(
            domain: NSCocoaErrorDomain,
            code: NSXPCConnectionReplyInvalid
        ) == .mustBlock
    )
}

@Test func anEntirelyUnrelatedErrorMustBlock() {
    #expect(
        DaemonConnectionAbsenceClassifier.classify(
            domain: NSPOSIXErrorDomain,
            code: 1
        ) == .mustBlock
    )
}

@Test func onlyAFailedCodeSigningRequirementMeansTheServiceCannotBeVerified() {
    #expect(DaemonPeerVerificationClassifier.cannotVerify(
        domain: NSCocoaErrorDomain,
        code: NSXPCConnectionCodeSigningRequirementFailure
    ))
    #expect(!DaemonPeerVerificationClassifier.cannotVerify(domain: NSCocoaErrorDomain, code: NSXPCConnectionInvalid))
    #expect(!DaemonPeerVerificationClassifier.cannotVerify(domain: NSCocoaErrorDomain, code: NSXPCConnectionInterrupted))
    #expect(!DaemonPeerVerificationClassifier.cannotVerify(domain: "OtherDomain", code: NSXPCConnectionCodeSigningRequirementFailure))
}
