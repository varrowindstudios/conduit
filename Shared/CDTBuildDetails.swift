import Foundation

/// The newest build, as the Mac describes it to the iPhone.
struct CDTBuildDetails: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    let version: CDTVersion
    let date: Date?
    /// Nil when the project doesn't use Git.
    let source: CDTSource?
}
