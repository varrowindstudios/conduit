import Foundation

/// The Mac's private address, and the link that hands it to the iPhone.
struct CDTAddress: Hashable, Sendable {
    static let port = 8444
    /// Web pages can't add this header to a request, so only the app can start or stop a build.
    static let requestHeader = "Conduit-Request"
    /// Tells the Mac which device is asking, so it can keep track of what each one downloads.
    static let deviceHeader = "Conduit-Device"
    /// The kind of device that's asking, such as "iPhone17,1", so the Mac can leave out what it can't use.
    static let modelHeader = "Conduit-Device-Model"
    /// What the device runs, so the Mac can build for it. Its values are those of `CDTPlatform`.
    static let platformHeader = "Conduit-Device-Platform"
    /// What the Mac offers on its own network, so a device there can wake it.
    static let wakeService = "_conduit._tcp"

    private static let linkScheme = "conduit"
    private static let linkHost = "connect"
    private static let parameter = "mac"
    /// Tailscale's own domain. Its addresses are only reachable on the owner's network.
    private static let domain = ".ts.net"

    let host: String

    init?(host: String) {
        guard host.hasSuffix(Self.domain),
              host.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == ".") })
        else { return nil }
        self.host = host
    }

    init?(link: URL) {
        guard link.scheme == Self.linkScheme, link.host() == Self.linkHost,
              let items = URLComponents(url: link, resolvingAgainstBaseURL: false)?.queryItems,
              let host = items.first(where: { $0.name == Self.parameter })?.value
        else { return nil }
        self.init(host: host)
    }

    /// The Mac's name, without the network it's on.
    var name: String { String(host.prefix { $0 != "." }) }

    var url: URL {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = host
        parts.port = Self.port
        parts.path = "/"
        return parts.url!
    }

    var link: URL {
        var parts = URLComponents()
        parts.scheme = Self.linkScheme
        parts.host = Self.linkHost
        parts.queryItems = [URLQueryItem(name: Self.parameter, value: host)]
        return parts.url!
    }
}
