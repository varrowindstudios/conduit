import Foundation

/// Reads the Git state of the folder a project is in.
struct CDTGit {
    private static let tool = URL(filePath: "/usr/bin/git")

    let folder: URL

    /// Nil when the folder isn't in a Git repository, or has no commits yet.
    func source() async throws -> CDTSource? {
        do {
            let commit = try await read(["rev-parse", "--short", "HEAD"])
            let branch = try await read(["branch", "--show-current"])
            let changes = try await read(["status", "--porcelain"])
            return CDTSource(branch: branch.isEmpty ? nil : branch, commit: commit, hasChanges: !changes.isEmpty)
        } catch is CDTCommand.Failure {
            return nil
        }
    }

    private func read(_ arguments: [String]) async throws -> String {
        // Without optional locks, this can't get in the way of Git commands that run at the same time.
        let data = try await CDTCommand(
            program: Self.tool, arguments: ["--no-optional-locks", "-C", folder.path] + arguments
        ).output()
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
