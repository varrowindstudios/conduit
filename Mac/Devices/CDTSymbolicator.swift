import Foundation

/// Replaces the addresses in a crash report with names and lines from the code, using Xcode's own script.
struct CDTSymbolicator {
    private static let python = URL(filePath: "/usr/bin/python3")
    private static let script = "Contents/SharedFrameworks/CoreSymbolicationDT.framework/Versions/A/Resources/CrashSymbolicator.py"
    /// Finding the system's own names can take a while.
    private static let timeLimit = Duration.seconds(300)

    /// `symbols` can hold those of several builds. The script picks the ones that match the report.
    func symbolicate(_ report: URL, symbols: URL, to result: URL) async throws {
        guard let xcode = CDTXcode.app else { throw CDTXcode.Problem.notInstalled }
        let arguments = [
            xcode.appending(path: Self.script).path, "--dsym", symbols.path, "--output", result.path, report.path
        ]
        _ = try await CDTCommand(program: Self.python, arguments: arguments, timeLimit: Self.timeLimit).output()
    }
}
