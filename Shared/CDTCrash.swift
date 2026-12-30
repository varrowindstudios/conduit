import Foundation

/// A crash of one of the projects' apps on a device.
struct CDTCrash: Codable, Identifiable, Hashable, Sendable {
    /// The report's file name, without its extension.
    let id: String
    let version: CDTVersion
    let date: Date
}
