import Foundation

/// What Conduit asks of the devices paired with Xcode. They only answer on the same network, or on a cable.
struct CDTDeviceControl {
    struct Device: Identifiable, Hashable, Sendable {
        let id: String
        let name: String
        let model: String
        /// The model as Apple advertises it.
        let modelName: String
        let platform: CDTPlatform
        /// What Xcode knows the device by.
        let hardwareID: String
        let isWired: Bool
        let hasDeveloperMode: Bool
    }

    private struct Answer<Result: Decodable>: Decodable {
        let result: Result
    }

    private struct DeviceList: Decodable {
        struct Entry: Decodable {
            struct Hardware: Decodable {
                let platform: String?
                let productType: String?
                let marketingName: String?
                let reality: String?
                let udid: String?
            }
            struct Connection: Decodable {
                let tunnelState: String?
                let transportType: String?
            }
            struct Status: Decodable {
                let name: String?
                let developerModeStatus: String?
            }
            let identifier: String
            let hardwareProperties: Hardware
            let connectionProperties: Connection
            let deviceProperties: Status
        }
        let devices: [Entry]
    }

    private struct AppList: Decodable {
        struct Entry: Decodable {
            let bundleIdentifier: String
            let version: String?
            let bundleVersion: String?
        }
        let apps: [Entry]
    }

    private struct FileList: Decodable {
        struct Entry: Decodable {
            let name: String
            let relativePath: String?
        }
        let files: [Entry]
    }

    private static let tool = URL(filePath: "/usr/bin/xcrun")
    /// A large app takes a while over Wi-Fi.
    private static let installTimeLimit = Duration.seconds(600)
    private static let crashLogs = ["--domain-type", "systemCrashLogs"]

    /// The devices that can answer now.
    func devices() async throws -> [Device] {
        try await ask(DeviceList.self, ["list", "devices"]).devices.compactMap { entry in
            guard let platform = entry.hardwareProperties.platform.flatMap(CDTPlatform.init(rawValue:)),
                  CDTPlatform.installable.contains(platform), entry.hardwareProperties.reality == "physical",
                  let state = entry.connectionProperties.tunnelState, state != "unavailable",
                  let model = entry.hardwareProperties.productType, let hardwareID = entry.hardwareProperties.udid
            else { return nil }
            return Device(
                id: entry.identifier, name: entry.deviceProperties.name ?? model, model: model,
                modelName: entry.hardwareProperties.marketingName ?? model, platform: platform,
                hardwareID: hardwareID,
                isWired: entry.connectionProperties.transportType == "wired",
                hasDeveloperMode: entry.deviceProperties.developerModeStatus == "enabled"
            )
        }
    }

    /// Nil when the app isn't on the device.
    func version(of app: String, on device: Device) async throws -> CDTVersion? {
        let apps = try await ask(
            AppList.self, ["device", "info", "apps", "--device", device.id, "--bundle-id", app]
        ).apps
        guard let found = apps.first(where: { $0.bundleIdentifier == app }), let version = found.version else {
            return nil
        }
        return CDTVersion(version: version, number: found.bundleVersion)
    }

    func install(_ app: URL, on device: Device) async throws {
        _ = try await CDTCommand(
            program: Self.tool, arguments: ["devicectl", "device", "install", "app", "--device", device.id, app.path],
            timeLimit: Self.installTimeLimit
        ).output()
    }

    /// Starts the app over when it's open already. It gets the link as if someone had tapped it.
    func open(_ app: String, with link: URL? = nil, on device: Device) async throws {
        let payload = link.map { ["--payload-url", $0.absoluteString] } ?? []
        _ = try await CDTCommand(
            program: Self.tool,
            arguments: ["devicectl", "device", "process", "launch", "--device", device.id, "--terminate-existing"]
                + payload + [app]
        ).output()
    }

    /// Where the device keeps its crash reports.
    func crashReports(on device: Device) async throws -> [String] {
        try await ask(
            FileList.self, ["device", "info", "files", "--device", device.id] + Self.crashLogs
        ).files.map { $0.relativePath ?? $0.name }
    }

    func copyCrashReport(_ path: String, from device: Device, to file: URL) async throws {
        _ = try await CDTCommand(program: Self.tool, arguments: [
            "devicectl", "device", "copy", "from", "--device", device.id,
            "--source", path, "--destination", file.path
        ] + Self.crashLogs).output()
    }

    /// Apple only promises to keep the JSON file the same, not what the tool prints.
    private func ask<Result: Decodable>(_ type: Result.Type, _ arguments: [String]) async throws -> Result {
        let file = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        _ = try await CDTCommand(
            program: Self.tool, arguments: ["devicectl"] + arguments + ["--json-output", file.path]
        ).output()
        return try JSONDecoder().decode(Answer<Result>.self, from: Data(contentsOf: file)).result
    }
}
