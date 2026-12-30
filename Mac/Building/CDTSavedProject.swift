import Foundation

/// An Xcode project that was added to Conduit.
struct CDTSavedProject: Codable, Identifiable, Hashable, Sendable {
    enum CodingKeys: String, CodingKey {
        case id, url, schemes, scheme, builds, downloads, installed, platforms, uploadPace
    }

    let id: UUID
    let url: URL
    /// The schemes that make an app Conduit can install.
    let schemes: [String]
    var scheme: String
    /// The newest build for each platform.
    var builds: [CDTBuild] = []
    /// The last build each device downloaded. Nil until the first download.
    var downloads: [UUID: UUID]?
    /// The version on each device: what it last downloaded, corrected whenever the Mac can check.
    var installed: [UUID: CDTVersion]?
    /// What the scheme can be uploaded for. Nil until it's been read.
    var platforms: [CDTPlatform]?
    /// How long the last upload took for each platform, in seconds.
    var uploadPace: TimeInterval?

    var name: String { url.deletingPathExtension().lastPathComponent }

    /// What to build for a device. Vision Pro also runs iOS apps, when there's nothing better.
    /// Nil when the project makes nothing for it.
    func target(for device: CDTPlatform) -> CDTPlatform? {
        // Until it's known, the best guess is what was asked for.
        guard let platforms else { return device }
        if platforms.contains(device) { return device }
        return device == .visionOS && platforms.contains(.iOS) ? .iOS : nil
    }

    /// The newest build that a device can use.
    func build(for device: CDTPlatform) -> CDTBuild? {
        target(for: device).flatMap { target in builds.first { ($0.platform ?? .iOS) == target } }
    }

    /// Adds a build and returns the one it replaces.
    mutating func keep(_ build: CDTBuild) -> CDTBuild? {
        let index = builds.firstIndex { ($0.platform ?? .iOS) == (build.platform ?? .iOS) }
        let replaced = index.map { builds.remove(at: $0) }
        builds.append(build)
        return replaced
    }

    /// How a device's copy compares with the newest build. Nil when it isn't known to have one.
    func copy(on device: UUID, of build: CDTBuild?) -> CDTCopy? {
        guard let build, let download = downloads?[device] else { return nil }
        // A download isn't always installed, so the version has to match too.
        let isLatest = download == build.id && installed?[device].map { $0 == build.fullVersion } != false
        return isLatest ? .latest : .outdated
    }
}
