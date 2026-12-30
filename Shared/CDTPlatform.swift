/// What an app can be archived for. The names are Xcode's own, for its destinations too.
enum CDTPlatform: String, Codable, CaseIterable, Sendable {
    case iOS, macOS, visionOS, tvOS, watchOS

    /// What Conduit itself runs on, and can install apps on.
    static let installable: [CDTPlatform] = [.iOS, .visionOS]

    var name: String { rawValue }
}
