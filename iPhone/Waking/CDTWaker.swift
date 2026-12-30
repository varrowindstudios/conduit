import Darwin
import Foundation
import Network

/// Wakes a sleeping Mac over the local network, in the two ways that macOS supports.
struct CDTWaker {
    private static let domain = "local."
    /// The port that's customary for wake packets. The network hardware doesn't look at it.
    private static let port: UInt16 = 9
    private static let marker = [UInt8](repeating: 0xFF, count: 6)
    private static let repeats = 16

    let address: CDTAddress
    let networks: [CDTWakeNetwork]

    /// Tries both ways, then leaves the Mac `time` to answer.
    func wake(for time: Duration) async {
        networks.forEach(sendPacket)
        // Connecting is enough: Bonjour wakes the Mac to answer. Nothing is sent.
        let service = NWEndpoint.service(
            name: address.name, type: CDTAddress.wakeService, domain: Self.domain, interface: nil
        )
        let connection = NWConnection(to: service, using: .tcp)
        connection.start(queue: .global())
        try? await Task.sleep(for: time)
        connection.cancel()
    }

    /// Sends a standard Wake-on-LAN packet. Network framework can't broadcast, so this uses a plain socket.
    /// iOS only lets it through once Apple has granted the app its multicast entitlement.
    private func sendPacket(to network: CDTWakeNetwork) {
        var target = sockaddr_in()
        target.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        target.sin_family = sa_family_t(AF_INET)
        target.sin_port = Self.port.bigEndian
        guard inet_pton(AF_INET, network.broadcast, &target.sin_addr) == 1 else { return }

        let descriptor = socket(AF_INET, SOCK_DGRAM, 0)
        guard descriptor >= 0 else { return }
        defer { close(descriptor) }
        var isOn: Int32 = 1
        setsockopt(descriptor, SOL_SOCKET, SO_BROADCAST, &isOn, socklen_t(MemoryLayout<Int32>.size))

        let packet = Self.marker + (0..<Self.repeats).flatMap { _ in network.hardware }
        let sent = withUnsafePointer(to: &target) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                sendto(descriptor, packet, packet.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        if sent < 0 { NSLog("Conduit couldn't send a wake packet: \(String(cString: strerror(errno)))") }
    }
}
