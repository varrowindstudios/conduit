import UIKit

/// How this device introduces itself to the Mac.
@MainActor
enum CDTDevice {
    static var id: String? { UIDevice.current.identifierForVendor?.uuidString }

    static let platform: CDTPlatform = {
        #if os(visionOS)
        .visionOS
        #else
        .iOS
        #endif
    }()

    /// Such as "iPhone17,1".
    static let model: String = {
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }()
}
