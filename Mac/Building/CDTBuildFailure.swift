import Foundation

/// Why there is no app to install.
enum CDTBuildFailure: Error {
    case lowSpace
    /// Xcode's own messages.
    case xcode([String])

    private static let marker = "error: "
    private static let mostErrors = 12

    /// Finds the errors in Xcode's log, without repeats and without the folders their files are in.
    init(log: String) {
        var errors: [String] = []
        /// Whether the last line was an error about Xcode's own work, which it explains on the next line.
        var isExplained = false
        for line in log.split(whereSeparator: \.isNewline) {
            if isExplained, line.first?.isWhitespace == true, let last = errors.popLast() {
                errors.append("\(last)\n\(line.trimmingCharacters(in: .whitespaces))")
            }
            isExplained = false
            guard let start = line.range(of: Self.marker) else { continue }
            let place = line[..<start.lowerBound].split(separator: "/").last.map(String.init) ?? ""
            let error = (place + line[start.upperBound...]).trimmingCharacters(in: .whitespaces)
            if !errors.contains(error) {
                errors.append(error)
                isExplained = place.isEmpty
            }
            if errors.count == Self.mostErrors { break }
        }
        self = .xcode(errors)
    }

    var messages: [String] {
        switch self {
        case .lowSpace: [String(localized: "Your Mac is almost out of space.")]
        case .xcode(let errors): errors
        }
    }
}
