import UniformTypeIdentifiers

/// The files that Xcode keeps its projects in.
enum CDTProjectType {
    private static let extensions = ["xcodeproj", "xcworkspace"]

    static let all = extensions.compactMap { UTType(filenameExtension: $0, conformingTo: .package) }
}
