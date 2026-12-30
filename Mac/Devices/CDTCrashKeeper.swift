import Foundation

/// Adds names from the code to a crash report and keeps it with its project.
enum CDTCrashKeeper {
    /// `file` keeps its name, which includes the app and the date. Does nothing when that report is kept already.
    static func keep(_ file: URL, for project: UUID) async throws {
        let name = file.lastPathComponent
        guard !CDTStorage.hasCrashReport(name, for: project) else { return }
        let result = try CDTStorage.makeCrashFolder(for: project).appending(path: name)

        let named = FileManager.default.temporaryDirectory
            .appending(path: "\(UUID().uuidString).\(CDTCrashReport.fileExtension)")
        defer { try? FileManager.default.removeItem(at: named) }
        var best = file
        do {
            try await CDTSymbolicator().symbolicate(file, symbols: CDTStorage.symbols(for: project), to: named)
            best = named
        } catch {
            // Still worth keeping without the names.
            NSLog("Conduit couldn't add names to \(name): \(error)")
        }
        // The same report can arrive in two ways at once.
        guard !CDTStorage.hasCrashReport(name, for: project) else { return }
        try FileManager.default.copyItem(at: best, to: result)
    }
}
