import Foundation

/// Why Conduit isn't on the device yet, and what to do about it.
enum CDTInstallProblem: Error {
    case noXcode
    case noTeam
    case noDevice
    case developerModeOff
    /// Xcode's own messages.
    case failed([String])

    var explanation: LocalizedStringResource {
        switch self {
        case .noXcode: "Install Xcode from the App Store, then open it once."
        case .noTeam:
            """
            In Xcode, go to Settings > Apple Accounts and sign in. Then click Manage Certificates and add Apple \
            Development.
            """
        case .noDevice:
            """
            Connect your iOS device with a cable, unlock it and tap Trust. For Vision Pro, open Settings > General > \
            Remote Devices on it, then pair it in Xcode under Window > Devices and Simulators.
            """
        case .developerModeOff: "On your device, turn on Developer Mode in Settings > Privacy & Security."
        case .failed: "Conduit couldn't be installed on your device."
        }
    }

    var details: [String] {
        guard case .failed(let messages) = self else { return [] }
        return messages
    }
}
