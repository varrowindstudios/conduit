import Foundation

/// The Git state a build was made from.
struct CDTSource: Codable, Hashable, Sendable {
    /// Nil when no branch is checked out.
    let branch: String?
    let commit: String
    let hasChanges: Bool
}
