import Foundation

/// Turns a project into an app that a device can install.
struct CDTBuilder {
    private struct AppInfo: Decodable {
        let CFBundleIdentifier: String
        let CFBundleExecutable: String
        let CFBundleShortVersionString: String?
        let CFBundleVersion: String?
    }

    /// Changes to the project's own settings, only for this build.
    private static let settings = [
        // Crash reports need the symbols, which a build for testing doesn't make by itself.
        "DEBUG_INFORMATION_FORMAT=dwarf-with-dsym",
        // Otherwise Xcode would have to hand these to the device.
        "EMBED_ASSET_PACKS_IN_PRODUCT_BUNDLE=YES"
    ]
    private static let zip = URL(filePath: "/usr/bin/ditto")
    private static let defaultVersion = "1.0"

    let project: CDTSavedProject
    let platform: CDTPlatform

    /// `report` hears about each stage as it starts.
    func build(report: @MainActor (CDTBuildStage) -> Void) async throws -> CDTBuild {
        let xcode = CDTXcode(project: project.url)
        await report(.building)
        try CDTStorage.checkSpace()
        let start = Date.now
        // Read first, because building can change files in the project.
        let source = try await CDTGit(folder: project.url.deletingLastPathComponent()).source()
        let id = UUID()
        let folder = try CDTStorage.makeFolder(for: id)
        do {
            return try await makeApp(id: id, in: folder, xcode: xcode, source: source, start: start, report: report)
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }

    /// Builds the way Xcode does to run an app, so only what changed since the last time is built again.
    private func makeApp(
        id: UUID, in folder: URL, xcode: CDTXcode, source: CDTSource?, start: Date,
        report: @MainActor (CDTBuildStage) -> Void
    ) async throws -> CDTBuild {
        let work = folder.appending(path: "Work", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: work) }
        let log = CDTStorage.log(for: project.id)
        try Data().write(to: log)

        try await CDTXcode.run(
            xcode.projectArguments + ["-scheme", project.scheme, "-destination", platform.destination] + Self.settings
                + [CDTXcode.signing, "build"],
            log: log
        )

        await report(.preparing)
        guard let product = try await xcode.product(of: project.scheme, for: platform) else {
            throw CDTBuildFailure.xcode([])
        }
        let info = try PropertyListDecoder().decode(
            AppInfo.self, from: Data(contentsOf: product.app.appending(path: "Info.plist"))
        )
        try await pack(product.app, as: CDTStorage.app(for: id), in: work)
        try CDTStorage.keepSymbols(from: product.symbols, for: project.id, build: id)
        return CDTBuild(
            id: id, title: project.name, identifier: info.CFBundleIdentifier,
            version: info.CFBundleShortVersionString ?? Self.defaultVersion, number: info.CFBundleVersion,
            executable: info.CFBundleExecutable, date: .now, source: source,
            duration: Date.now.timeIntervalSince(start), platform: platform
        )
    }

    /// Devices install a zip file with the app in a folder named Payload.
    private func pack(_ app: URL, as file: URL, in work: URL) async throws {
        let payload = work.appending(path: "Payload", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: payload, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: app, to: payload.appending(path: app.lastPathComponent))
        _ = try await CDTCommand(program: Self.zip, arguments: [
            "-c", "-k", "--norsrc", "--noextattr", "--noacl", "--keepParent", payload.path, file.path
        ], timeLimit: CDTXcode.buildTimeLimit).output()
    }
}
