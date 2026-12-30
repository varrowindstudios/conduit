import Foundation

/// A network the Mac is on, with what a wake packet needs to reach it there.
struct CDTWakeNetwork: Codable, Hashable, Sendable {
    /// The six bytes that identify the Mac's network hardware.
    let hardware: [UInt8]
    /// The IPv4 address that reaches everything on the network.
    let broadcast: String
}
