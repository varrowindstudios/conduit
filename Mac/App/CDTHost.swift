import Foundation
import Observation

/// Holds the projects, runs their builds and keeps the Mac reachable for the iPhone.
@MainActor
@Observable
final class CDTHost {
    private struct Run {
        var stage: CDTBuildStage
        /// How long the last one like it took.
        var expected: TimeInterval?
        var errors: [String] = []
        var start = Date.now
    }

    private struct UploadRun {
        var upload: CDTUpload
        let start = Date.now
    }

    enum AddProblem: Error {
        /// None of the project's schemes makes an app that Conduit can install.
        case noApp
        case unreadable
    }

    private static let connectedKey = "HasConnected"
    private static let checkInterval = Duration.seconds(60)
    /// How long a build is expected to take when there's no earlier one to go by.
    private static let usualDuration: TimeInterval = 300
    /// What's left on the progress bar once the expected time is up.
    private static let remainder = 0.1

    private(set) var projects: [CDTSavedProject] = []
    /// Projects whose schemes are still being read.
    private(set) var adding: [URL] = []
    /// Nil until the first check is done.
    private(set) var connection: CDTConnection?
    /// Whether an iPhone has ever used this Mac.
    private(set) var hasConnected = UserDefaults.standard.bool(forKey: CDTHost.connectedKey)
    private(set) var crashes: [UUID: [CDTCrash]] = [:]

    private var runs: [UUID: Run] = [:]
    private var uploads: [UUID: UploadRun] = [:]
    /// The build or upload that's running for each project. They'd get in each other's way in Xcode.
    @ObservationIgnored private var jobs: [UUID: Task<Void, Never>] = [:]
    @ObservationIgnored private var server: CDTServer?
    @ObservationIgnored private var upkeep: Task<Void, Never>?
    @ObservationIgnored private var connecting: Task<Void, Never>?
    /// What kind of device each visitor is.
    @ObservationIgnored private var models: [UUID: String] = [:]
    @ObservationIgnored private var beacon: CDTBeacon?
    @ObservationIgnored private var lastDeviceCheck: ContinuousClock.Instant?
    @ObservationIgnored private var isCheckingDevices = false
    let installer = CDTPhoneInstaller()
    private let deviceCheck = CDTDeviceCheck()
    private let tailscale = CDTTailscale()
    private let wakefulness = CDTWakefulness()

    /// Set while the iPhone can reach this Mac.
    var identity: CDTTailscale.Identity? {
        guard case .ready(let identity) = connection else { return nil }
        return identity
    }

    /// Whether something is being built, uploaded or installed on a device.
    var isWorking: Bool { !jobs.isEmpty || installer.isInstalling }

    // MARK: Starting and stopping

    func start() {
        CDTStorage.removeWork()
        do {
            try CDTStorage.prepare()
            projects = try CDTStorage.loadProjects()
            CDTStorage.removeBuilds(except: Set(projects.flatMap(\.builds).map(\.id)))
            loadCrashes()
        } catch {
            NSLog("Conduit couldn't load its projects: \(error)")
        }
        Task { for project in projects { await readPlatforms(of: project.id) } }
        upkeep = Task {
            while !Task.isCancelled {
                await checkConnection()
                try? await Task.sleep(for: Self.checkInterval)
            }
        }
    }

    func shutDown() async {
        upkeep?.cancel()
        connecting?.cancel()
        // Otherwise it could share the address again after it is turned off below.
        await connecting?.value
        jobs.values.forEach { $0.cancel() }
        for build in jobs.values { await build.value }
        await installer.stop()
        server?.stop()
        beacon?.stop()
        await tailscale.stopSharing()
    }

    /// More work can start while it waits.
    func finishWork() async {
        while isWorking {
            for job in jobs.values { await job.value }
            await installer.finish()
        }
    }

    /// Repeated, because Tailscale can be turned on, off or signed in to at any time.
    /// The setup window asks too, so everyone waits for the same check instead of starting a second server.
    func checkConnection() async {
        if let connecting { return await connecting.value }
        // The setup window can still be open while Conduit quits.
        guard upkeep?.isCancelled != true else { return }
        let check = Task { await connect() }
        connecting = check
        await check.value
        connecting = nil
    }

    private func connect() async {
        let server: CDTServer
        do {
            server = try await runningServer()
        } catch {
            NSLog("Conduit's server didn't start: \(error)")
            connection = .blocked
            return
        }
        let found = await tailscale.connect(to: server.address)
        guard !Task.isCancelled else { return }
        if connection != found { connection = found }
        if let identity { offerWaking(as: identity.address.name) }
    }

    private func runningServer() async throws -> CDTServer {
        if let server { return server }
        let server = try CDTServer { [weak self] request in
            await self?.response(to: request) ?? .empty(.notFound)
        }
        try await server.start()
        self.server = server
        return server
    }

    private func offerWaking(as name: String) {
        guard beacon?.name != name else { return }
        beacon?.stop()
        do {
            beacon = try CDTBeacon(name: name)
        } catch {
            NSLog("Conduit couldn't offer to be woken: \(error)")
            beacon = nil
        }
    }

    // MARK: Projects

    func add(_ url: URL) async throws {
        guard !adding.contains(url), !projects.contains(where: { $0.url == url }) else { return }
        adding.append(url)
        defer { adding.removeAll { $0 == url } }
        let schemes: [String]
        do {
            schemes = try await CDTXcode(project: url).appSchemes()
        } catch {
            NSLog("Conduit couldn't read \(url.path): \(error)")
            throw AddProblem.unreadable
        }
        guard let first = schemes.first else { throw AddProblem.noApp }
        let name = url.deletingPathExtension().lastPathComponent
        let scheme = schemes.contains(name) ? name : first
        let id = UUID()
        projects.append(CDTSavedProject(id: id, url: url, schemes: schemes, scheme: scheme))
        projects.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        save()
        Task { await readPlatforms(of: id) }
    }

    func remove(_ id: UUID) {
        jobs[id]?.cancel()
        guard let index = projects.firstIndex(where: { $0.id == id }) else { return }
        let project = projects.remove(at: index)
        runs[id] = nil
        uploads[id] = nil
        crashes[id] = nil
        save()
        CDTStorage.removeFiles(for: id)
        for build in project.builds { CDTStorage.remove(build.id) }
    }

    func choose(scheme: String, for id: UUID) {
        guard let index = projects.firstIndex(where: { $0.id == id }) else { return }
        projects[index].scheme = scheme
        projects[index].platforms = nil
        save()
        Task { await readPlatforms(of: id) }
    }

    /// Takes Xcode a few seconds, so it's done ahead of time.
    private func readPlatforms(of id: UUID) async {
        guard let project = projects.first(where: { $0.id == id }) else { return }
        do {
            let found = try await CDTXcode(project: project.url).destinations(of: project.scheme)
            let platforms = CDTPlatform.allCases.filter { found[$0] != nil }
            // The project can be removed or get another scheme meanwhile.
            guard let index = projects.firstIndex(where: { $0.id == id }), projects[index].scheme == project.scheme,
                  projects[index].platforms != platforms
            else { return }
            projects[index].platforms = platforms
            save()
        } catch {
            NSLog("Conduit couldn't read the platforms of \(project.name): \(error)")
        }
    }

    func recordDownload(of build: UUID, from id: UUID, by device: UUID) {
        guard let index = projects.firstIndex(where: { $0.id == id }) else { return }
        projects[index].downloads = (projects[index].downloads ?? [:]).merging([device: build]) { $1 }
        if let current = projects[index].builds.first(where: { $0.id == build }) {
            projects[index].installed = (projects[index].installed ?? [:]).merging([device: current.fullVersion]) { $1 }
        }
        save()
        // Gives iOS time to install it before looking.
        lastDeviceCheck = .now
    }

    /// Called for every request from an owner's device.
    func noteVisit(from visitor: CDTVisitor) {
        wakefulness.noteRequest()
        if let device = visitor.id, let model = visitor.model { models[device] = model }
        if visitor.id != nil { rememberConnecting() }
        checkDevices()
    }

    private func rememberConnecting() {
        guard !hasConnected else { return }
        hasConnected = true
        UserDefaults.standard.set(true, forKey: Self.connectedKey)
    }

    // MARK: Devices nearby

    /// Only while someone uses the iPhone app, and never more often than the interval.
    private func checkDevices() {
        if let lastDeviceCheck, lastDeviceCheck.duration(to: .now) < Self.checkInterval { return }
        guard !isCheckingDevices, projects.contains(where: { !$0.builds.isEmpty }) else { return }
        isCheckingDevices = true
        Task {
            let start = ContinuousClock.now
            let findings = await deviceCheck.run(for: projects)
            // A download during the check makes its findings out of date.
            if lastDeviceCheck.map({ $0 < start }) ?? true { findings.forEach(correct) }
            loadCrashes()
            lastDeviceCheck = .now
            isCheckingDevices = false
        }
    }

    private func correct(_ finding: CDTDeviceCheck.Finding) {
        let devices = models.filter { $0.value == finding.model }.keys
        guard devices.count == 1, let device = devices.first,
              let index = projects.firstIndex(where: { $0.id == finding.project }),
              projects[index].installed?[device] != finding.version
        else { return }
        var installed = projects[index].installed ?? [:]
        installed[device] = finding.version
        projects[index].installed = installed
        if finding.version == nil { projects[index].downloads?[device] = nil }
        save()
    }

    /// Keeps a crash report that someone sent from their device. False when it's not about one of the projects.
    func receiveReport(_ data: Data, name: String) -> Bool {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let file = folder.appending(path: name)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: file)
        } catch {
            NSLog("Conduit couldn't save a report: \(error)")
        }
        guard let report = CDTCrashReport(file: file), let project = projects.first(where: { project in
            project.builds.contains { report.isAbout($0.identifier) }
        }) else {
            try? FileManager.default.removeItem(at: folder)
            return false
        }
        // Adding the names can take longer than the iPhone waits for an answer.
        Task {
            defer { try? FileManager.default.removeItem(at: folder) }
            do {
                try await CDTCrashKeeper.keep(file, for: project.id)
            } catch {
                NSLog("Conduit couldn't keep \(name): \(error)")
            }
            loadCrashes()
        }
        return true
    }

    private func loadCrashes() {
        for project in projects {
            let found = CDTStorage.crashReports(for: project.id).compactMap { CDTCrashReport(file: $0)?.crash }
                .sorted { $0.date > $1.date }
            if crashes[project.id] != found { crashes[project.id] = found }
        }
    }

    // MARK: Describing projects

    /// Without a visitor's ID there's nothing to install or compare.
    func describe(_ project: CDTSavedProject, for visitor: CDTVisitor) -> CDTProject {
        let run = runs[project.id]
        let device = visitor.id, build = project.build(for: visitor.platform)
        let stage = run?.stage ?? (build == nil ? .idle : .ready)
        var manifest: URL?
        if let build, let identity, let device {
            manifest = CDTManifest.url(for: build, device: device, address: identity.address)
        }
        return CDTProject(
            id: project.id, name: project.name, stage: stage,
            progress: run.flatMap {
                $0.stage.isRunning ? progress(since: $0.start, of: $0.expected ?? Self.usualDuration) : nil
            },
            errors: run?.errors ?? [], latest: build?.details, manifest: manifest,
            copy: device.flatMap { project.copy(on: $0, of: build) },
            installed: device.flatMap { project.installed?[$0] },
            crashes: crashes[project.id], platforms: project.platforms, upload: upload(of: project)
        )
    }

    private func upload(of project: CDTSavedProject) -> CDTUpload? {
        guard let run = uploads[project.id] else { return nil }
        var upload = run.upload
        if upload.isRunning {
            let expected = (project.uploadPace ?? Self.usualDuration) * Double(upload.platforms.count)
            upload.progress = progress(since: run.start, of: expected)
        }
        return upload
    }

    /// Xcode doesn't say how far it is. This slows down as the expected time runs out, but never stops.
    private func progress(since start: Date, of expected: TimeInterval) -> Double {
        1 - pow(Self.remainder, Date.now.timeIntervalSince(start) / expected)
    }

    private func save() {
        do {
            try CDTStorage.save(projects)
        } catch {
            NSLog("Conduit couldn't save its projects: \(error)")
        }
    }

    // MARK: Builds

    func build(_ id: UUID, for visitor: CDTVisitor) {
        guard jobs[id] == nil, let project = projects.first(where: { $0.id == id }),
              let platform = project.target(for: visitor.platform)
        else { return }
        runs[id] = Run(stage: .building, expected: project.build(for: visitor.platform)?.duration)
        uploads[id] = nil
        let model = visitor.id.flatMap { models[$0] }
        start(id) { await self.run(project, on: platform, for: visitor.id, model: model) }
    }

    private func start(_ id: UUID, _ work: @escaping () async -> Void) {
        jobs[id] = Task {
            // Keeps the Mac awake until the work is done.
            let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Building")
            defer { ProcessInfo.processInfo.endActivity(activity) }
            await wakefulness.during { await work() }
            jobs[id] = nil
        }
    }

    /// Stops the build or the upload, whichever is running.
    func stop(_ id: UUID) { jobs[id]?.cancel() }

    private func run(
        _ project: CDTSavedProject, on platform: CDTPlatform, for device: UUID?, model: String?
    ) async {
        let id = project.id
        do {
            let build = try await CDTBuilder(project: project, platform: platform).build { runs[id]?.stage = $0 }
            var isInstalled = false
            if let model { isInstalled = await CDTNearbyRun().run(build, on: model) }
            finish(id, with: build)
            if isInstalled, let device { recordDownload(of: build.id, from: id, by: device) }
        } catch is CancellationError {
            runs[id] = nil
        } catch let failure as CDTBuildFailure {
            runs[id] = Run(stage: .failed, errors: failure.messages)
        } catch {
            NSLog("Conduit couldn't build \(project.name): \(error)")
            runs[id] = Run(stage: .failed)
        }
    }

    private func finish(_ id: UUID, with build: CDTBuild) {
        runs[id] = nil
        guard let index = projects.firstIndex(where: { $0.id == id }) else {
            // The project was removed meanwhile.
            CDTStorage.removeFiles(for: id)
            CDTStorage.remove(build.id)
            return
        }
        let replaced = projects[index].keep(build)
        save()
        if let replaced { CDTStorage.remove(replaced.id) }
        // The project can support something else by now.
        Task { await readPlatforms(of: id) }
    }

    // MARK: Uploads

    func upload(_ id: UUID, for chosen: [CDTPlatform]) {
        guard jobs[id] == nil, let project = projects.first(where: { $0.id == id }) else { return }
        // In the usual order, without repeats or anything the project isn't for.
        let platforms = (project.platforms ?? []).filter(chosen.contains)
        guard let first = CDTUploadStep.steps(for: platforms).first else { return }
        uploads[id] = UploadRun(upload: CDTUpload(id: UUID(), platforms: platforms, step: first))
        start(id) { await self.upload(project, for: platforms) }
    }

    private func upload(_ project: CDTSavedProject, for platforms: [CDTPlatform]) async {
        let id = project.id
        do {
            try await CDTUploader(project: project).upload(for: platforms) { uploads[id]?.upload.step = $0 }
            if let start = uploads[id]?.start, let index = projects.firstIndex(where: { $0.id == id }) {
                projects[index].uploadPace = Date.now.timeIntervalSince(start) / Double(platforms.count)
                save()
            }
            uploads[id]?.upload.outcome = .done
        } catch is CancellationError {
            uploads[id] = nil
        } catch {
            NSLog("Conduit couldn't upload \(project.name): \(error)")
            uploads[id]?.upload.errors = (error as? CDTBuildFailure)?.messages ?? []
            uploads[id]?.upload.outcome = .failed
        }
    }
}
