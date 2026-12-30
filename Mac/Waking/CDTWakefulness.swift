import Foundation
import IOKit.pwr_mgt

/// Stops the Mac from going back to sleep while a device is using it. A wake over the network is otherwise brief.
@MainActor
final class CDTWakefulness {
    private static let name = "Conduit is in use" as CFString

    private var visit = IOPMAssertionID(kIOPMNullAssertionID)

    /// Lasts as long as the Mac's own sleep timer, starting over with every request.
    func noteRequest() {
        let result = IOPMDeclareNetworkClientActivity(Self.name, &visit)
        if result != kIOReturnSuccess { NSLog("Conduit couldn't keep the Mac awake for a request: \(result)") }
    }

    /// Lasts until the build is done, also when the iPhone is gone by then.
    func during<Result>(_ work: () async -> Result) async -> Result {
        var build = IOPMAssertionID(kIOPMNullAssertionID)
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertNetworkClientActive as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), Self.name, &build
        )
        if result != kIOReturnSuccess { NSLog("Conduit couldn't keep the Mac awake for a build: \(result)") }
        defer { if result == kIOReturnSuccess { IOPMAssertionRelease(build) } }
        return await work()
    }
}
