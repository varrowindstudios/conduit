extension CDTPlatform {
    /// Any device, connected or not.
    var destination: String { "generic/platform=\(rawValue)" }

    /// What the project's settings call it.
    var sdk: String {
        switch self {
        case .iOS: "iphoneos"
        case .macOS: "macosx"
        case .visionOS: "xros"
        case .tvOS: "appletvos"
        case .watchOS: "watchos"
        }
    }
}
