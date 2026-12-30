import Foundation

/// Runs a command-line tool. Canceling the task interrupts the tool, the way Control-C does.
struct CDTCommand {
    struct Failure: Error {
        let status: Int32
    }

    let program: URL
    let arguments: [String]
    var environment = CDTXcode.environment
    var timeLimit: Duration = .seconds(60)

    /// Adds everything the tool prints to `log` and returns its exit status.
    func run(addingTo log: URL) async throws -> Int32 {
        let file = try FileHandle(forWritingTo: log)
        defer { try? file.close() }
        try file.seekToEnd()
        return try await run(output: file, errors: file)
    }

    /// What the tool prints, without its error messages.
    func output() async throws -> Data {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        FileManager.default.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600])
        defer { try? FileManager.default.removeItem(at: url) }
        let file = try FileHandle(forWritingTo: url)
        defer { try? file.close() }
        let status = try await run(output: file, errors: .nullDevice)
        guard status == 0 else { throw Failure(status: status) }
        return try Data(contentsOf: url)
    }

    private func run(output: FileHandle, errors: FileHandle) async throws -> Int32 {
        try Task.checkCancellation()
        let process = Process()
        process.executableURL = program
        process.arguments = arguments
        process.environment = ProcessInfo.processInfo.environment.merging(environment) { $1 }
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = errors
        let limit = Task {
            try await Task.sleep(for: timeLimit)
            if process.isRunning { process.terminate() }
        }
        defer { limit.cancel() }
        let status = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (finished: CheckedContinuation<Int32, Error>) in
                process.terminationHandler = { finished.resume(returning: $0.terminationStatus) }
                do {
                    try process.run()
                    // Covers a cancellation that arrived just before the tool started.
                    if Task.isCancelled { process.interrupt() }
                } catch {
                    process.terminationHandler = nil
                    finished.resume(throwing: error)
                }
            }
        } onCancel: {
            if process.isRunning { process.interrupt() }
        }
        try Task.checkCancellation()
        return status
    }
}
