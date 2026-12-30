import Foundation

/// Reads one of Apple's crash reports: a line of JSON about the app, then the report itself, also JSON.
struct CDTCrashReport {
    static let fileExtension = "ips"

    private struct Header: Decodable {
        let bundleID: String?
        let timestamp: String
        let app_version: String?
        let build_version: String?
    }

    private struct Body: Decodable {
        struct Problem: Decodable {
            let type: String?
            let signal: String?
            let subtype: String?
        }
        struct Termination: Decodable {
            let indicator: String?
        }
        struct Thread: Decodable {
            let frames: [Frame]?
        }
        struct Frame: Decodable {
            let imageIndex: Int?
            let imageOffset: Int?
            let symbol: String?
            let sourceFile: String?
            let sourceLine: Int?
        }
        struct Image: Decodable {
            let name: String?
        }
        let exception: Problem?
        let termination: Termination?
        /// What the app itself said about the problem, by library.
        let asi: [String: [String]]?
        let faultingThread: Int?
        let lastExceptionBacktrace: [Frame]?
        let threads: [Thread]?
        let usedImages: [Image]?
    }

    private static let dateFormat = "yyyy-MM-dd HH:mm:ss.SS Z"

    private let app: String?
    let crash: CDTCrash
    private let body: Data

    init?(file: URL) {
        guard let data = try? Data(contentsOf: file), let end = data.firstIndex(of: UInt8(ascii: "\n")),
              let header = try? JSONDecoder().decode(Header.self, from: data[..<end])
        else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = Self.dateFormat
        guard let date = formatter.date(from: header.timestamp) else { return nil }
        app = header.bundleID
        crash = CDTCrash(
            id: file.deletingPathExtension().lastPathComponent,
            version: CDTVersion(version: header.app_version ?? "", number: header.build_version), date: date
        )
        body = Data(data[data.index(after: end)...])
    }

    /// Also true for the app's extensions, whose identifiers start with the app's own.
    func isAbout(_ identifier: String) -> Bool {
        app == identifier || app?.hasPrefix("\(identifier).") == true
    }

    /// The reason for the crash and the code that was running, in Apple's own terms.
    func text() throws -> String {
        let report = try JSONDecoder().decode(Body.self, from: body)
        let problem = [report.exception?.type, report.exception?.signal, report.exception?.subtype]
        var reason = [problem.compactMap { $0 }.joined(separator: " "), report.termination?.indicator ?? ""]
        reason += (report.asi ?? [:]).sorted { $0.key < $1.key }.flatMap(\.value)

        let thread = report.faultingThread.flatMap { index in
            report.threads.flatMap { $0.indices.contains(index) ? $0[index].frames : nil }
        }
        // An uncaught exception has its own list, which is the one that shows where it came from.
        let traces = [report.lastExceptionBacktrace, thread].compactMap { $0 }.map { frames in
            frames.enumerated().map { line(for: $1, at: $0, images: report.usedImages ?? []) }
                .joined(separator: "\n")
        }
        return ([reason.filter { !$0.isEmpty }.joined(separator: "\n")] + traces).joined(separator: "\n\n")
    }

    private func line(for frame: Body.Frame, at index: Int, images: [Body.Image]) -> String {
        var image: String?
        if let place = frame.imageIndex, images.indices.contains(place) { image = images[place].name }
        let offset = frame.imageOffset.map { "+ \($0)" }
        let source = frame.sourceFile.map { file in "(\(file)\(frame.sourceLine.map { ":\($0)" } ?? ""))" }
        return [String(index), image, frame.symbol ?? offset, source].compactMap { $0 }.joined(separator: " ")
    }
}
