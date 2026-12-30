import Foundation
import Network

/// Offers a service on the local network that says nothing and does nothing.
/// While the Mac sleeps, Bonjour can keep the offer up on its behalf and wake it when a device connects.
final class CDTBeacon: Sendable {
    let name: String
    private let listener: NWListener

    init(name: String) throws {
        self.name = name
        listener = try NWListener(using: .tcp)
        listener.service = NWListener.Service(name: name, type: CDTAddress.wakeService)
        listener.newConnectionHandler = { $0.cancel() }
        listener.start(queue: .global(qos: .utility))
    }

    func stop() { listener.cancel() }
}
