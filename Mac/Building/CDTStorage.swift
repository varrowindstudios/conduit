import Foundation

/// Where Conduit keeps its projects, finished apps and crash reports. Only this Mac's user can read it.
enum CDTStorage {
    private static let privateFolder: [FileAttributeKey: Any] = [.posixPermissions: 0o700]
    /// Older versions can still crash after a new build, and their reports need their own symbols.
    private static let mostSymbols = 3
    private static let symbolsExtension = "dSYM"
    private static let archiveExtension = "xcarchive"
    private static let leastFreeBytes: Int64 = 5_000_000_000

    static let home = URL.applicationSupportDirectory.appending(path: "Conduit", directoryHint: .isDirectory)
    private static let projectsFile = home.appending(path: "Projects.json")
    private static let builds = home.appending(path: "Builds", directoryHint: .isDirectory)
    private static let uploads = home.appending(path: "Uploads", directoryHint: .isDirectory)
    private static let installs = home.appending(path: "Installs", directoryHint: .isDirectory)
    private static let logs = home.appending(path: "Logs", directoryHint: .isDirectory)
    private static let symbols = home.appending(path: "Symbols", directoryHint: .isDirectory)
    /// Where Xcode keeps its own archives, so these show up in its Organizer too.
    private static let archives = URL.libraryDirectory.appending(path: "Developer/Xcode/Archives")
    private static let crashes = home.appending(path: "Crashes", directoryHint: .isDirectory)

    static func prepare() throws {
        for folder in [home, builds, logs, symbols, crashes] { try make(folder) }
    }

    private static func make(_ folder: URL) throws {
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true, attributes: privateFolder
        )
    }

    private static func contents(of folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.creationDateKey]
        )) ?? []
    }

    /// Before anything that takes a lot of it.
    static func checkSpace() throws {
        let values = try home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        if let free = values.volumeAvailableCapacityForImportantUsage, free < leastFreeBytes {
            throw CDTBuildFailure.lowSpace
        }
    }

    // MARK: Projects

    static func loadProjects() throws -> [CDTSavedProject] {
        guard FileManager.default.fileExists(atPath: projectsFile.path) else { return [] }
        return try JSONDecoder().decode([CDTSavedProject].self, from: Data(contentsOf: projectsFile))
    }

    static func save(_ projects: [CDTSavedProject]) throws {
        try JSONEncoder().encode(projects).write(to: projectsFile, options: .atomic)
    }

    static func log(for project: UUID) -> URL {
        logs.appending(path: "\(project.uuidString).log")
    }

    /// Removes everything that was kept for a project, except its builds.
    static func removeFiles(for project: UUID) {
        for url in [log(for: project), symbols(for: project), crashes(for: project)] {
            try? FileManager.default.removeItem(at: url)
        }
    }

    // MARK: Builds

    static func app(for build: UUID) -> URL {
        folder(for: build).appending(path: CDTPath.app)
    }

    static func folder(for build: UUID) -> URL {
        builds.appending(path: build.uuidString, directoryHint: .isDirectory)
    }

    static func makeFolder(for build: UUID) throws -> URL {
        let folder = folder(for: build)
        try make(folder)
        return folder
    }

    static func remove(_ build: UUID) {
        try? FileManager.default.removeItem(at: folder(for: build))
    }

    /// Clears what a build left behind if Conduit quit in the middle of it. Only for launch, when nothing is building.
    static func removeBuilds(except kept: Set<UUID>) {
        for id in contents(of: builds).compactMap({ UUID(uuidString: $0.lastPathComponent) }) where !kept.contains(id) {
            remove(id)
        }
    }

    // MARK: Uploads

    /// Holds what an upload needs while it runs, including the key.
    static func makeUploadFolder() throws -> URL {
        let folder = uploads.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try make(folder)
        return folder
    }

    // MARK: Installing Conduit on an iPhone

    static let installLog = logs.appending(path: "Install.log")

    static func makeInstallFolder() throws -> URL {
        let folder = installs.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try make(folder)
        return folder
    }

    /// Clears what's left if Conduit quit in the middle of an upload or an installation. Only for launch.
    static func removeWork() {
        for folder in [uploads, installs] { try? FileManager.default.removeItem(at: folder) }
    }

    // MARK: Archives

    /// A new name in a folder for today, the way Xcode sorts them.
    static func makeArchivePlace(for name: String) throws -> URL {
        let style = Date.ISO8601FormatStyle(timeZone: .current)
        let day = archives.appending(path: Date.now.formatted(style.year().month().day()), directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: day, withIntermediateDirectories: true)
        let time = Date.now.formatted(style.time(includingFractionalSeconds: false).timeSeparator(.omitted))
        return day.appending(path: "\(name) \(time).\(archiveExtension)", directoryHint: .isDirectory)
    }

    // MARK: Symbols

    /// Holds a folder of symbols for each of the project's last builds.
    static func symbols(for project: UUID) -> URL {
        symbols.appending(path: project.uuidString, directoryHint: .isDirectory)
    }

    /// Copies them, because Xcode replaces its own with the next build.
    static func keepSymbols(from folder: URL, for project: UUID, build: UUID) throws {
        let found = contents(of: folder).filter { $0.pathExtension == symbolsExtension }
        guard !found.isEmpty else { return }
        let home = symbols(for: project)
        let kept = home.appending(path: build.uuidString, directoryHint: .isDirectory)
        try make(home)
        try make(kept)
        for item in found {
            try FileManager.default.copyItem(at: item, to: kept.appending(path: item.lastPathComponent))
        }
        let newestFirst = contents(of: home).sorted { creationDate(of: $0) > creationDate(of: $1) }
        for old in newestFirst.dropFirst(mostSymbols) { try FileManager.default.removeItem(at: old) }
    }

    private static func creationDate(of url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
    }

    // MARK: Crash reports

    static func crashes(for project: UUID) -> URL {
        crashes.appending(path: project.uuidString, directoryHint: .isDirectory)
    }

    static func makeCrashFolder(for project: UUID) throws -> URL {
        let folder = crashes(for: project)
        try make(folder)
        return folder
    }

    static func hasCrashReport(_ name: String, for project: UUID) -> Bool {
        FileManager.default.fileExists(atPath: crashes(for: project).appending(path: name).path)
    }

    static func crashReports(for project: UUID) -> [URL] {
        contents(of: crashes(for: project)).filter { $0.pathExtension == CDTCrashReport.fileExtension }
    }
}
