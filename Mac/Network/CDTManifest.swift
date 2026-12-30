import Foundation

/// Tells iOS which app to install and where to download it.
struct CDTManifest: Encodable {
    private struct Item: Encodable {
        let assets: [Asset]
        let metadata: Metadata
    }

    private struct Asset: Encodable {
        let kind = "software-package"
        let url: String
    }

    private struct Metadata: Encodable {
        let kind = "software"
        let bundleIdentifier: String
        let bundleVersion: String
        let title: String

        enum CodingKeys: String, CodingKey {
            case kind, title
            case bundleIdentifier = "bundle-identifier"
            case bundleVersion = "bundle-version"
        }
    }

    private let items: [Item]

    init(build: CDTBuild, device: UUID, address: CDTAddress) {
        let app = Self.folder(for: build, device: device, address: address).appending(path: CDTPath.app)
        items = [Item(
            assets: [Asset(url: app.absoluteString)],
            metadata: Metadata(bundleIdentifier: build.identifier, bundleVersion: build.version, title: build.title)
        )]
    }

    static func url(for build: CDTBuild, device: UUID, address: CDTAddress) -> URL {
        folder(for: build, device: device, address: address).appending(path: CDTPath.manifest)
    }

    /// Each device gets its own links, because iOS downloads the app without saying which device it's for.
    private static func folder(for build: CDTBuild, device: UUID, address: CDTAddress) -> URL {
        address.url.appending(path: CDTPath.builds)
            .appending(path: build.id.uuidString).appending(path: device.uuidString)
    }

    func data() throws -> Data {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .xml
        return try encoder.encode(self)
    }
}
