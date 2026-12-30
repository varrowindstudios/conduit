import Foundation

/// Archives a project and uploads it to App Store Connect, with the key from the keychain.
/// Without one, Xcode tries the Apple account that's signed in to it.
struct CDTUploader {
    /// The options Xcode reads for an export. It takes care of build numbers that are used already.
    private struct Options: Encodable {
        let method = "app-store-connect"
        let destination = "upload"
    }

    private static let optionsFile = "ExportOptions.plist"
    /// Large apps take long on a slow connection.
    private static let uploadTimeLimit = Duration.seconds(3 * 60 * 60)

    let project: CDTSavedProject

    /// `report` hears about each step as it starts.
    func upload(for platforms: [CDTPlatform], report: @MainActor (CDTUploadStep) -> Void) async throws {
        let xcode = CDTXcode(project: project.url)
        // Read again, because the project can have changed since the platforms were listed.
        let destinations = try await xcode.destinations(of: project.scheme)

        let work = try CDTStorage.makeUploadFolder()
        defer { try? FileManager.default.removeItem(at: work) }
        let options = work.appending(path: Self.optionsFile)
        try PropertyListEncoder().encode(Options()).write(to: options)
        let access = try [CDTXcode.signing] + (CDTKeychain.key()?.arguments(in: work) ?? [])

        for platform in platforms {
            guard let destination = destinations[platform] else { throw CDTBuildFailure.xcode([]) }
            try CDTStorage.checkSpace()
            await report(CDTUploadStep(kind: .archiving, platform: platform))
            let archive = try CDTStorage.makeArchivePlace(for: "\(project.name) \(platform.name)")
            try await run(
                xcode.projectArguments + [
                    "-scheme", project.scheme, "-destination", destination, "-archivePath", archive.path
                ] + access + ["archive"],
                limit: CDTXcode.buildTimeLimit
            )
            await report(CDTUploadStep(kind: .uploading, platform: platform))
            try await run(
                [
                    "-exportArchive", "-archivePath", archive.path, "-exportOptionsPlist", options.path,
                    "-exportPath", work.appending(path: platform.name).path
                ] + access,
                limit: Self.uploadTimeLimit
            )
        }
    }

    /// Starts the log over, so an earlier step's messages can't pass for this one's errors.
    private func run(_ arguments: [String], limit: Duration) async throws {
        let log = CDTStorage.log(for: project.id)
        try Data().write(to: log)
        try await CDTXcode.run(arguments, log: log, timeLimit: limit)
    }
}
