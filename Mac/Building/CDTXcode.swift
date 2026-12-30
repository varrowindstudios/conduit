import AppKit

/// What Conduit asks of Xcode, through its command-line tool. Projects don't have to be open for it.
struct CDTXcode {
    enum Problem: Error {
        case notInstalled
    }

    private struct Listing: Decodable {
        struct Contents: Decodable {
            let schemes: [String]?
        }
        let project: Contents?
        let workspace: Contents?
    }

    private struct Target: Decodable {
        let buildSettings: [String: String]

        func isApp(for platform: CDTPlatform) -> Bool {
            buildSettings["PRODUCT_TYPE"] == "com.apple.product-type.application"
                && buildSettings["PLATFORM_NAME"] == platform.sdk
        }
    }

    /// Where Xcode puts what it builds.
    struct Product {
        let app: URL
        /// Holds the symbols, next to other things.
        let symbols: URL
    }

    private static let tool = URL(filePath: "/usr/bin/xcodebuild")
    private static let bundleIdentifier = "com.apple.dt.Xcode"
    /// Lets Xcode make the certificates and profiles it needs, as it does in its own window.
    static let signing = "-allowProvisioningUpdates"
    private static let workspaceExtension = "xcworkspace"
    /// Reading a project can include downloading its packages.
    private static let readTimeLimit = Duration.seconds(300)
    static let buildTimeLimit = Duration.seconds(60 * 60)

    /// Nil when Xcode isn't installed. It can be anywhere, and have any name.
    static var app: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) }

    /// Makes the command-line tools use the Xcode that projects open in. Otherwise they fail on a Mac
    /// that's set up to use only Apple's separate command-line tools.
    static var environment: [String: String] {
        app.map { ["DEVELOPER_DIR": $0.appending(path: "Contents/Developer").path] } ?? [:]
    }

    let project: URL

    var projectArguments: [String] {
        [project.pathExtension == Self.workspaceExtension ? "-workspace" : "-project", project.path]
    }

    /// The schemes that make an app Conduit can install, in the project's own order.
    func appSchemes() async throws -> [String] {
        let data = try await read(["-list", "-json"])
        let listing = try JSONDecoder().decode(Listing.self, from: data)
        let schemes = (listing.workspace ?? listing.project)?.schemes ?? []
        var found: [String] = []
        for scheme in schemes where try await installableApp(of: scheme) != nil { found.append(scheme) }
        return found
    }

    /// The settings of the scheme's app for the first platform it can be installed on. Nil when there's none.
    private func installableApp(of scheme: String) async throws -> [String: String]? {
        for platform in CDTPlatform.installable {
            do {
                if let settings = try await app(of: scheme, for: platform) { return settings }
            } catch is CDTCommand.Failure {
                // Xcode refuses the destination when the scheme isn't for that platform.
                continue
            }
        }
        return nil
    }

    private func app(of scheme: String, for platform: CDTPlatform) async throws -> [String: String]? {
        let data = try await read(
            ["-scheme", scheme, "-showBuildSettings", "-json", "-destination", platform.destination]
        )
        return try JSONDecoder().decode([Target].self, from: data).first { $0.isApp(for: platform) }?.buildSettings
    }

    /// Nil when the scheme doesn't make an app for the platform anymore.
    func product(of scheme: String, for platform: CDTPlatform) async throws -> Product? {
        guard let settings = try await app(of: scheme, for: platform),
              let app = settings["CODESIGNING_FOLDER_PATH"], let symbols = settings["DWARF_DSYM_FOLDER_PATH"]
        else { return nil }
        return Product(app: URL(filePath: app), symbols: URL(filePath: symbols))
    }

    /// What the scheme's app can be archived for, and the destination that Xcode knows each by.
    func destinations(of scheme: String) async throws -> [CDTPlatform: String] {
        guard let settings = try await installableApp(of: scheme) else { return [:] }
        let supported = (settings["SUPPORTED_PLATFORMS"] ?? "").split(separator: " ").map(String.init)
        var found: [CDTPlatform: String] = [:]
        for platform in CDTPlatform.allCases where supported.contains(platform.sdk) {
            found[platform] = platform.destination
        }
        if found[.macOS] == nil, settings["SUPPORTS_MACCATALYST"] == "YES" {
            found[.macOS] = "generic/platform=macOS,variant=Mac Catalyst"
        }
        return found
    }

    /// Runs Xcode's tool. When it fails, the errors come from the log.
    static func run(_ arguments: [String], log: URL, timeLimit: Duration = buildTimeLimit) async throws {
        let command = CDTCommand(program: tool, arguments: arguments, timeLimit: timeLimit)
        guard try await command.run(addingTo: log) == 0 else {
            throw CDTBuildFailure(log: String(decoding: try Data(contentsOf: log), as: UTF8.self))
        }
    }

    private func read(_ arguments: [String]) async throws -> Data {
        try await CDTCommand(
            program: Self.tool, arguments: projectArguments + arguments, timeLimit: Self.readTimeLimit
        ).output()
    }
}
