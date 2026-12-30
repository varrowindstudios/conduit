import Foundation

/// A web request. Only crash reports and uploads to TestFlight come with a body.
struct CDTHTTPRequest: Sendable {
    enum Method: String, Sendable {
        case get = "GET", head = "HEAD", post = "POST"
    }

    static let end = Data("\r\n\r\n".utf8)
    static let longest = 16 * 1024
    static let longestBody = 32 * 1024 * 1024

    let method: Method
    /// The path's parts, without the query.
    private(set) var path: [String]
    var body = Data()
    private let headers: [String: [String]]

    /// `head` is everything before the blank line.
    init?(head: Data) {
        guard let text = String(data: head, encoding: .utf8) else { return nil }
        let lines = text.components(separatedBy: "\r\n")
        let parts = lines[0].components(separatedBy: " ")
        guard parts.count == 3, let method = Method(rawValue: parts[0]), parts[1].hasPrefix("/"),
              parts[2].hasPrefix("HTTP/1.")
        else { return nil }
        self.method = method
        path = parts[1].prefix { $0 != "?" }.split(separator: "/").map(String.init)
        var headers: [String: [String]] = [:]
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { return nil }
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            headers[line[..<colon].lowercased(), default: []].append(value)
        }
        self.headers = headers
    }

    /// Takes the secret off the front of the path. False when it isn't there.
    mutating func removeSecret(_ secret: String) -> Bool {
        guard path.first == secret else { return false }
        path.removeFirst()
        return true
    }

    /// Nil when the request doesn't say, or says something that makes no sense.
    var bodyLength: Int? {
        if headers["transfer-encoding"] != nil { return nil }
        guard headers["content-length"] != nil else { return 0 }
        return header("Content-Length").flatMap(Int.init).flatMap { $0 < 0 ? nil : $0 }
    }

    /// Nil when the header is missing, or sent more than once and so can't be trusted.
    func header(_ name: String) -> String? {
        guard let values = headers[name.lowercased()], values.count == 1 else { return nil }
        return values[0]
    }
}
