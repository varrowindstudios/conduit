import Foundation

/// A finished app, ready to install. Builds made by earlier versions of Conduit lack the optional details.
struct CDTBuild: Codable, Hashable, Sendable {
    let id: UUID
    let title: String
    let identifier: String
    let version: String
    let number: String?
    /// The name of the app's program, which crash reports are named after.
    let executable: String?
    let date: Date?
    let source: CDTSource?
    /// How long the build took, in seconds.
    let duration: TimeInterval?
    /// Nil for iOS, from before Conduit built for anything else.
    let platform: CDTPlatform?

    var fullVersion: CDTVersion { CDTVersion(version: version, number: number) }
    var details: CDTBuildDetails { CDTBuildDetails(id: id, version: fullVersion, date: date, source: source) }
}
