import Foundation

/// Conduit's app for devices, which comes with the Mac app as source code. Apple only lets a device run apps that are
/// signed for it, so Xcode builds this one with the team of whoever uses it.
struct CDTPhoneApp {
    private static let source = Bundle.main.resourceURL?.appending(path: "iPhone App", directoryHint: .isDirectory)
    private static let project = "Conduit.xcodeproj"
    private static let scheme = "Conduit"
    private static let configuration = "Release"
    private static let signingFile = "Config/Local.xcconfig"

    let team: CDTSigningTeam

    /// No two teams can use the same identifier, so the team's own ID is part of it.
    private var identifierPrefix: String { "conduit.\(team.id.lowercased())" }

    private var identifier: String { "\(identifierPrefix).conduit" }

    /// Opens the app with a link that connects it to this Mac, so nobody has to scan the code.
    func open(with link: URL, on device: CDTDeviceControl.Device) async throws {
        try await CDTDeviceControl().open(identifier, with: link, on: device)
    }

    /// Builds in a copy, because the Mac app itself can't be changed.
    func install(on device: CDTDeviceControl.Device) async throws {
        guard let source = Self.source else { throw CocoaError(.fileNoSuchFile) }
        try CDTStorage.checkSpace()
        let work = try CDTStorage.makeInstallFolder()
        defer { try? FileManager.default.removeItem(at: work) }
        let copy = work.appending(path: "Source", directoryHint: .isDirectory)
        try FileManager.default.copyItem(at: source, to: copy)
        try Data("DEVELOPMENT_TEAM = \(team.id)\nBUNDLE_ID_PREFIX = \(identifierPrefix)\n".utf8)
            .write(to: copy.appending(path: Self.signingFile))

        let products = work.appending(path: "Products", directoryHint: .isDirectory)
        let log = CDTStorage.installLog
        try Data().write(to: log)
        try await CDTXcode.run(
            CDTXcode(project: copy.appending(path: Self.project)).projectArguments + [
                "-scheme", Self.scheme, "-configuration", Self.configuration,
                // Names the device, so that Xcode can add it to the team when it's new.
                "-destination", "platform=\(device.platform.rawValue),id=\(device.hardwareID)",
                "-derivedDataPath", products.path,
                CDTXcode.signing, "-allowProvisioningDeviceRegistration", "build"
            ],
            log: log
        )
        let folder = "Build/Products/\(Self.configuration)-\(device.platform.sdk)"
        try await CDTDeviceControl().install(products.appending(path: "\(folder)/Conduit.app"), on: device)
    }
}
