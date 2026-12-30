import Foundation
import Network

/// A small web server that only this Mac can reach. Tailscale passes the iPhone's requests on to it.
/// One request per connection keeps it simple.
final class CDTServer: Sendable {
    typealias Handler = @Sendable (CDTHTTPRequest) async -> CDTHTTPResponse

    private static let port: UInt16 = 48444
    private static let chunkBytes = 256 * 1024
    private static let requestTimeLimit = Duration.seconds(15)
    /// Longer, for a report sent over a slow cellular connection.
    private static let bodyTimeLimit = Duration.seconds(120)

    /// Where Tailscale passes requests on to. Other programs on this Mac could claim to be Tailscale, so the path
    /// holds a secret that only Tailscale is given. It's new every time Conduit starts.
    var address: String { "http://127.0.0.1:\(Self.port)/\(secret)" }

    private let secret = UUID().uuidString
    private let listener: NWListener
    private let queue = DispatchQueue(label: "Conduit Server")
    private let handler: Handler

    init(handler: @escaping Handler) throws {
        self.handler = handler
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .init(rawValue: Self.port)!)
        parameters.allowLocalEndpointReuse = true
        listener = try NWListener(using: parameters)
    }

    /// Returns once the server is ready, or throws when it can't start.
    func start() async throws {
        listener.newConnectionHandler = { [weak self] connection in
            guard let self else { return connection.cancel() }
            connection.start(queue: queue)
            Task { await self.answer(connection) }
        }
        try await withCheckedThrowingContinuation { (started: CheckedContinuation<Void, Error>) in
            listener.stateUpdateHandler = { [listener] state in
                switch state {
                case .ready: started.resume()
                case .failed(let error), .waiting(let error): started.resume(throwing: error)
                default: return
                }
                listener.stateUpdateHandler = nil
            }
            listener.start(queue: queue)
        }
    }

    func stop() { listener.cancel() }

    // MARK: Requests

    private func answer(_ connection: NWConnection) async {
        defer { connection.cancel() }
        do {
            guard let (head, rest) = try await readHead(from: connection) else { return }
            guard var request = CDTHTTPRequest(head: head), let length = request.bodyLength else {
                return try await send(.empty(.badRequest), on: connection, withBody: true)
            }
            // Before the body, so a stranger can't make this Mac hold on to a large one.
            guard request.removeSecret(secret) else {
                return try await send(.empty(.forbidden), on: connection, withBody: true)
            }
            guard length <= CDTHTTPRequest.longestBody else {
                return try await send(.empty(.tooLarge), on: connection, withBody: true)
            }
            guard let body = try await readBody(of: length, startingWith: rest, from: connection) else { return }
            request.body = body
            try await send(await handler(request), on: connection, withBody: request.method != .head)
        } catch {
            // The visitor left. There's nobody to tell.
        }
    }

    /// The head, and whatever came along of the body. Nil when the visitor sends too much or takes too long.
    private func readHead(from connection: NWConnection) async throws -> (head: Data, rest: Data)? {
        let limit = hangUp(on: connection, after: Self.requestTimeLimit)
        defer { limit.cancel() }
        var received = Data()
        while received.count < CDTHTTPRequest.longest {
            guard let data = try await receive(from: connection) else { return nil }
            received += data
            if let end = received.range(of: CDTHTTPRequest.end) {
                return (received[..<end.lowerBound], Data(received[end.upperBound...]))
            }
        }
        return nil
    }

    /// Nil when the visitor leaves early.
    private func readBody(
        of length: Int, startingWith rest: Data, from connection: NWConnection
    ) async throws -> Data? {
        let limit = hangUp(on: connection, after: Self.bodyTimeLimit)
        defer { limit.cancel() }
        var received = rest
        while received.count < length {
            guard let data = try await receive(from: connection) else { return nil }
            received += data
        }
        return received.prefix(length)
    }

    private func hangUp(on connection: NWConnection, after time: Duration) -> Task<Void, Error> {
        Task {
            try await Task.sleep(for: time)
            connection.cancel()
        }
    }

    private func receive(from connection: NWConnection) async throws -> Data? {
        try await withCheckedThrowingContinuation { received in
            connection.receive(minimumIncompleteLength: 1, maximumLength: CDTHTTPRequest.longest) { data, _, _, error in
                if let error { received.resume(throwing: error) } else { received.resume(returning: data) }
            }
        }
    }

    // MARK: Responses

    private func send(_ response: CDTHTTPResponse, on connection: NWConnection, withBody: Bool) async throws {
        switch response.body {
        case .data(let data):
            try await send(response.head(length: data.count) + (withBody ? data : Data()), on: connection)
        case .file(let url, let sent):
            guard let file = try? FileHandle(forReadingFrom: url) else {
                return try await send(.empty(.notFound), on: connection, withBody: withBody)
            }
            defer { try? file.close() }
            let length = try file.seekToEnd()
            try file.seek(toOffset: 0)
            try await send(response.head(length: Int(length)), on: connection)
            while withBody, let chunk = try file.read(upToCount: Self.chunkBytes), !chunk.isEmpty {
                try await send(chunk, on: connection)
            }
            if withBody { await sent() }
        }
        try await send(nil, on: connection, isLast: true)
    }

    /// Waits until the data is on its way, so a large app is never all in memory.
    private func send(_ data: Data?, on connection: NWConnection, isLast: Bool = false) async throws {
        try await withCheckedThrowingContinuation { (sent: CheckedContinuation<Void, Error>) in
            connection.send(
                content: data, contentContext: isLast ? .finalMessage : .defaultMessage, isComplete: isLast,
                completion: .contentProcessed { error in
                    if let error { sent.resume(throwing: error) } else { sent.resume() }
                }
            )
        }
    }
}
