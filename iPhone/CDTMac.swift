import Foundation
import Observation

/// The Mac as the iPhone knows it: where it is and what it's building.
@MainActor
@Observable
final class CDTMac {
    private enum Key {
        static let address = "MacHost"
        static let networks = "MacNetworks"
        static let awaited = "AwaitedBuilds"
        static let hasReached = "HasReachedMac"
    }

    /// The Mac answered, but not with what was asked for. So it's awake.
    private struct Refusal: Error {}

    private enum Status {
        static let success = 200
        static let unknownApp = 422
    }

    private enum Waking {
        static let attempts = 6
        static let interval = Duration.seconds(10)
        static let check = Duration.seconds(1)
    }

    private static let timeLimit: TimeInterval = 10
    /// Longer, for a slow cellular connection.
    private static let reportTimeLimit: TimeInterval = 60

    private(set) var address: CDTAddress?
    private(set) var projects: [CDTProject] = []
    private(set) var isReachable = true
    /// False until the Mac has answered once.
    private(set) var hasAnswered = false
    var isWaking: Bool { waking != nil }
    /// Projects whose awaited build is done, until iOS has been asked to install it.
    private(set) var toInstall: [CDTProject.ID] = []

    private var waking: Task<Void, Never>?
    /// Trying once is enough, until the Mac has answered or someone comes back to the app.
    @ObservationIgnored private var hasTriedWaking = false
    /// Whether this Mac has ever answered. Until then, a missing connection is a likelier problem than sleep.
    @ObservationIgnored private var hasReached = UserDefaults.standard.bool(forKey: Key.hasReached) {
        didSet {
            guard hasReached != oldValue else { return }
            UserDefaults.standard.set(hasReached, forKey: Key.hasReached)
        }
    }
    /// Where the Mac was when it last answered. It can't say so while it sleeps.
    @ObservationIgnored private var networks: [CDTWakeNetwork] = []
    /// Saved, so a build still gets installed if iOS closes the app while the Mac is busy.
    @ObservationIgnored private var awaited: [CDTAwaitedBuild] = [] {
        didSet {
            guard awaited != oldValue else { return }
            UserDefaults.standard.set(try? JSONEncoder().encode(awaited), forKey: Key.awaited)
        }
    }
    @ObservationIgnored private let session: URLSession
    #if os(iOS)
    @ObservationIgnored private let buildWatch = CDTBuildWatch()
    #endif

    init() {
        let defaults = UserDefaults.standard
        address = defaults.string(forKey: Key.address).flatMap(CDTAddress.init(host:))
        if let saved = defaults.data(forKey: Key.networks) {
            networks = (try? JSONDecoder().decode([CDTWakeNetwork].self, from: saved)) ?? []
        }
        if let saved = defaults.data(forKey: Key.awaited) {
            awaited = (try? JSONDecoder().decode([CDTAwaitedBuild].self, from: saved)) ?? []
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = Self.timeLimit
        session = URLSession(configuration: configuration)
    }

    // MARK: Connecting

    func connect(to address: CDTAddress) {
        UserDefaults.standard.set(address.host, forKey: Key.address)
        self.address = address
        keep([])
        projects = []
        awaited = []
        toInstall = []
        hasAnswered = false
        hasReached = false
        isReachable = true
        stopWaking()
    }

    /// For when someone comes back to the app.
    func start() async {
        hasTriedWaking = false
        await refresh()
        await learnNetworks()
    }

    func refresh() async {
        guard let address else { return }
        do {
            let found = try await answer([CDTProject].self, to: request(CDTPath.projects, at: address))
            guard address == self.address else { return }
            if projects != found { projects = found }
            checkAwaited()
            hasAnswered = true
            noteAnswer()
        } catch {
            // Leaving the app or the screen isn't the Mac's fault.
            if !Task.isCancelled, address == self.address { noteFailure(error) }
        }
    }

    private func noteAnswer() {
        isReachable = true
        hasReached = true
        stopWaking()
    }

    /// Only silence can mean that the Mac is asleep.
    private func noteFailure(_ error: Error) {
        isReachable = false
        if error is URLError {
            if hasReached { wake() }
        } else {
            stopWaking()
        }
    }

    // MARK: Waking

    private func learnNetworks() async {
        guard let address, isReachable,
              let found = try? await answer([CDTWakeNetwork].self, to: request(CDTPath.networks, at: address)),
              address == self.address
        else { return }
        keep(found)
    }

    private func keep(_ networks: [CDTWakeNetwork]) {
        guard networks != self.networks else { return }
        self.networks = networks
        UserDefaults.standard.set(try? JSONEncoder().encode(networks), forKey: Key.networks)
    }

    private func wake() {
        guard let address, !isWaking, !hasTriedWaking else { return }
        hasTriedWaking = true
        let waker = CDTWaker(address: address, networks: networks)
        waking = Task {
            for _ in 0..<Waking.attempts where !Task.isCancelled { await waker.wake(for: Waking.interval) }
            // A canceled one has been replaced already.
            if !Task.isCancelled { waking = nil }
        }
    }

    private func stopWaking() {
        hasTriedWaking = false
        guard isWaking else { return }
        waking?.cancel()
        waking = nil
    }

    /// The list is refreshed all the while, which is what notices that the Mac is awake.
    private func waitForWaking() async -> Bool {
        while isWaking, !Task.isCancelled { try? await Task.sleep(for: Waking.check) }
        return isReachable
    }

    // MARK: Building

    func build(_ project: CDTProject) async {
        await change(project, CDTPath.build)
        guard let started = projects.first(where: { $0.id == project.id }), started.stage.isRunning else { return }
        awaited.removeAll { $0.project == started.id }
        let build = CDTAwaitedBuild(started)
        awaited.append(build)
        await follow(.build(build), of: started)
    }

    func upload(_ project: CDTProject, for platforms: [CDTPlatform]) async {
        await change(project, CDTPath.upload, body: try? JSONEncoder().encode(platforms))
        guard let started = projects.first(where: { $0.id == project.id }), let upload = started.upload,
              upload.isRunning
        else { return }
        await follow(.upload(upload), of: started)
    }

    /// visionOS has no background task for this. There, the window just stays open.
    private func follow(_ work: CDTFollowedWork, of project: CDTProject) async {
        #if os(iOS)
        await buildWatch.follow(work, of: project, on: self)
        #endif
    }

    /// Finds the awaited builds that are done. Those that failed or were stopped are no longer awaited.
    private func checkAwaited() {
        let running = awaited.filter { build in
            projects.contains { $0.id == build.project && $0.stage.isRunning }
        }
        guard running != awaited else { return }
        // When the device is nearby, the Mac has installed the build already.
        let done = projects.filter { project in
            project.stage == .ready && project.copy != .latest
                && awaited.contains { $0.project == project.id && $0.hasEnded(as: project) }
        }
        toInstall += done.map(\.id).filter { !toInstall.contains($0) }
        awaited = running
    }

    /// The link that makes iOS install the next finished build. Each is only handed out once.
    func takeInstallLink() -> URL? {
        guard !toInstall.isEmpty else { return nil }
        let id = toInstall.removeFirst()
        return projects.first { $0.id == id }?.installLink(from: address)
    }

    /// Stops its build or its upload, whichever is running.
    func stop(_ project: CDTProject) async { await change(project, CDTPath.stop) }

    private func change(_ project: CDTProject, _ action: String, body: Data? = nil) async {
        _ = await reach { try await self.send(action, for: project, body: body) }
    }

    /// Tries once more after waking the Mac, if it didn't answer. Nil when it still doesn't.
    private func reach<Value>(_ attempt: () async throws -> Value) async -> Value? {
        do {
            return try await attempt()
        } catch {
            hasTriedWaking = false
            noteFailure(error)
        }
        guard await waitForWaking() else { return nil }
        return try? await attempt()
    }

    private func send(_ action: String, for project: CDTProject, body: Data?) async throws {
        guard let address else { return }
        var request = request(CDTPath.projects, project.id.uuidString, action, at: address)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue(action, forHTTPHeaderField: CDTAddress.requestHeader)
        let changed = try await answer(CDTProject.self, to: request)
        if let index = projects.firstIndex(where: { $0.id == changed.id }) { projects[index] = changed }
        noteAnswer()
    }

    // MARK: Crash reports

    /// Nil when the Mac doesn't answer.
    func report(of crash: CDTCrash, in project: CDTProject) async -> String? {
        guard let address else { return nil }
        let request = request(CDTPath.projects, project.id.uuidString, CDTPath.crashes, crash.id, at: address)
        return (try? await data(for: request)).map { String(decoding: $0, as: UTF8.self) }
    }

    func send(_ report: CDTSharedReport) async -> CDTReportResult {
        await reach { try await self.sendOnce(report) } ?? .unreachable
    }

    private func sendOnce(_ report: CDTSharedReport) async throws -> CDTReportResult {
        guard let address else { return .unreachable }
        var request = request(CDTPath.reports, report.name, at: address)
        request.httpMethod = "POST"
        request.httpBody = report.data
        request.timeoutInterval = Self.reportTimeLimit
        request.setValue(CDTPath.reports, forHTTPHeaderField: CDTAddress.requestHeader)
        let (_, status) = try await load(request)
        switch status {
        case Status.success: return .sent
        case Status.unknownApp: return .unknownApp
        default: throw Refusal()
        }
    }

    // MARK: Requests

    private func request(_ path: String..., at address: CDTAddress) -> URLRequest {
        URLRequest(url: path.reduce(address.url) { $0.appending(path: $1) })
    }

    private func answer<Value: Decodable>(_ type: Value.Type, to request: URLRequest) async throws -> Value {
        try JSONDecoder().decode(type, from: await data(for: request))
    }

    private func data(for request: URLRequest) async throws -> Data {
        let (data, status) = try await load(request)
        guard status == Status.success else { throw Refusal() }
        return data
    }

    private func load(_ request: URLRequest) async throws -> (data: Data, status: Int?) {
        var request = request
        request.setValue(CDTDevice.id, forHTTPHeaderField: CDTAddress.deviceHeader)
        request.setValue(CDTDevice.model, forHTTPHeaderField: CDTAddress.modelHeader)
        request.setValue(CDTDevice.platform.rawValue, forHTTPHeaderField: CDTAddress.platformHeader)
        let (data, response) = try await session.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode)
    }
}
