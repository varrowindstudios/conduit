import Darwin

/// Lists the local networks this Mac is on, so the iPhone can wake it there later.
enum CDTNetworks {
    private static let hardwareBytes = 6

    static func current() -> [CDTWakeNetwork] {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return [] }
        defer { freeifaddrs(first) }

        var hardware: [String: [UInt8]] = [:]
        var broadcasts: [String: String] = [:]
        for entry in sequence(first: first, next: { $0?.pointee.ifa_next }).compactMap({ $0?.pointee }) {
            // Leaves out anything without real network hardware, such as a VPN.
            guard entry.ifa_flags & UInt32(IFF_UP) != 0, entry.ifa_flags & UInt32(IFF_BROADCAST) != 0,
                  let address = entry.ifa_addr
            else { continue }
            let name = String(cString: entry.ifa_name)
            switch Int32(address.pointee.sa_family) {
            case AF_LINK: hardware[name] = hardwareAddress(at: address)
            case AF_INET: broadcasts[name] = entry.ifa_dstaddr.flatMap(text)
            default: break
            }
        }
        return broadcasts.sorted { $0.key < $1.key }.compactMap { name, broadcast in
            hardware[name].map { CDTWakeNetwork(hardware: $0, broadcast: broadcast) }
        }
    }

    /// The address follows the interface's name, in the same piece of memory.
    private static func hardwareAddress(at address: UnsafeMutablePointer<sockaddr>) -> [UInt8]? {
        address.withMemoryRebound(to: sockaddr_dl.self, capacity: 1) { link in
            guard Int(link.pointee.sdl_alen) == hardwareBytes,
                  let start = MemoryLayout<sockaddr_dl>.offset(of: \.sdl_data)
            else { return nil }
            let bytes = UnsafeRawPointer(link) + start + Int(link.pointee.sdl_nlen)
            return [UInt8](UnsafeRawBufferPointer(start: bytes, count: hardwareBytes))
        }
    }

    private static func text(of address: UnsafeMutablePointer<sockaddr>) -> String? {
        var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        let result = getnameinfo(
            address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST
        )
        return result == 0 ? String(cString: host) : nil
    }
}
