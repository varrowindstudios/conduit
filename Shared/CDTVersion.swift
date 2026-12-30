import Foundation

/// An app's version and build number, as the finished app reports them.
struct CDTVersion: Codable, Hashable, Sendable {
    let version: String
    /// Nil for builds made before Conduit kept it.
    let number: String?

    /// Leaves out a build number that says nothing new.
    var text: String {
        guard let number, number != version else { return version }
        return "\(version) (\(number))"
    }
}
