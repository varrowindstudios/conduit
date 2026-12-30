import Foundation

/// How the app on a device compares with the latest build, as far as the Mac can tell from its downloads.
enum CDTCopy: String, Codable, Sendable {
    case latest, outdated
}
