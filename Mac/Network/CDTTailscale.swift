import AppKit

/// Shares Conduit's server on the owner's private Tailscale network, and nowhere else.
struct CDTTailscale {
    /// Who this Mac belongs to and where it can be reached.
    struct Identity: Equatable, Sendable {
        let address: CDTAddress
        let login: String
        /// Whether a device that Conduit runs on uses Tailscale with the same account.
        let hasDevice: Bool
    }

    private struct Status: Decodable {
        struct Device: Decodable {
            let DNSName: String?
            let UserID: Int
            let OS: String?
        }
        struct Person: Decodable {
            let LoginName: String
        }
        let BackendState: String
        let CertDomains: [String]?
        let `Self`: Device?
        let User: [String: Person]?
        let Peer: [String: Device]?
    }

    /// The download from Tailscale's website, and the one from the App Store.
    private static let bundleIdentifiers = ["io.tailscale.ipn.macsys", "io.tailscale.ipn.macos"]
    /// Where it ends up when it's installed without its app.
    private static let programs = ["/usr/local/bin/tailscale", "/opt/homebrew/bin/tailscale"]
    private static let running = "Running"
    /// What Tailscale calls the systems that Conduit runs on.
    private static let systems = CDTPlatform.installable.map(\.rawValue)

    /// Nil when Tailscale is missing, or installed without its app.
    static var app: URL? {
        bundleIdentifiers.lazy.compactMap(NSWorkspace.shared.urlForApplication(withBundleIdentifier:)).first
    }

    /// Shares the server if Tailscale is ready for it, and says what's missing otherwise.
    func connect(to server: String) async -> CDTConnection {
        guard let command = command(["status", "--json"]) else { return .missing }
        // Tailscale answers with an error while it isn't open.
        guard let data = try? await command.output(),
              let status = try? JSONDecoder().decode(Status.self, from: data), status.BackendState == Self.running
        else { return .off }
        guard status.CertDomains?.isEmpty == false else { return .insecure }
        guard let identity = identity(from: status), await share(server) else { return .blocked }
        return .ready(identity)
    }

    private func identity(from status: Status) -> Identity? {
        guard let device = status.`Self`, let name = device.DNSName,
              let login = status.User?[String(device.UserID)]?.LoginName,
              let address = CDTAddress(host: name.trimmingCharacters(in: CharacterSet(charactersIn: ".")))
        else { return nil }
        let hasDevice = status.Peer?.values.contains { peer in
            peer.OS.map(Self.systems.contains) == true && peer.UserID == device.UserID
        } == true
        return Identity(address: address, login: login, hasDevice: hasDevice)
    }

    private func share(_ server: String) async -> Bool {
        let arguments = ["serve", "--bg", "--https=\(CDTAddress.port)", server]
        return (try? await command(arguments)?.output()) != nil
    }

    func stopSharing() async {
        _ = try? await command(["serve", "--https=\(CDTAddress.port)", "off"])?.output()
    }

    private func command(_ arguments: [String]) -> CDTCommand? {
        let inApp = Self.app.map { $0.appending(path: "Contents/MacOS/Tailscale").path }
        let programs = [inApp].compactMap { $0 } + Self.programs
        guard let program = programs.first(where: FileManager.default.isExecutableFile) else { return nil }
        return CDTCommand(
            program: URL(filePath: program), arguments: arguments, environment: ["TAILSCALE_BE_CLI": "1"],
            timeLimit: .seconds(30)
        )
    }
}
