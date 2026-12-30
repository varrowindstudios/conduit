import Foundation

struct CDTHTTPResponse: Sendable {
    enum Status: String, Sendable {
        case ok = "200 OK"
        case badRequest = "400 Bad Request"
        case forbidden = "403 Forbidden"
        case notFound = "404 Not Found"
        case tooLarge = "413 Content Too Large"
        case unknownApp = "422 Unprocessable Content"
    }

    enum Body: Sendable {
        case data(Data)
        /// `sent` runs once a visitor has been sent the whole file.
        case file(URL, sent: @Sendable () async -> Void)
    }

    let status: Status
    let type: String
    let body: Body

    static func empty(_ status: Status) -> Self { Self(status: status, type: "text/plain", body: .data(Data())) }
    static func text(_ text: String) -> Self {
        Self(status: .ok, type: "text/plain; charset=utf-8", body: .data(Data(text.utf8)))
    }
    static func json(_ data: Data) -> Self { Self(status: .ok, type: "application/json", body: .data(data)) }
    static func propertyList(_ data: Data) -> Self { Self(status: .ok, type: "text/xml", body: .data(data)) }
    static func file(_ url: URL, sent: @escaping @Sendable () async -> Void) -> Self {
        Self(status: .ok, type: "application/octet-stream", body: .file(url, sent: sent))
    }

    func head(length: Int) -> Data {
        Data("""
        HTTP/1.1 \(status.rawValue)\r
        Content-Type: \(type)\r
        Content-Length: \(length)\r
        Cache-Control: no-store\r
        X-Content-Type-Options: nosniff\r
        Connection: close\r
        \r

        """.utf8)
    }
}
