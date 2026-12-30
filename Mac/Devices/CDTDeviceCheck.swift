import Foundation

/// Finds out what's really installed on the devices nearby, and collects crash reports of the projects' apps.
actor CDTDeviceCheck {
    struct Finding: Sendable {
        let project: UUID
        let model: String
        /// Nil when the app isn't on the device.
        let version: CDTVersion?
    }

    /// The first check can find years of reports.
    private static let mostReports = 20

    private let control = CDTDeviceControl()
    /// Reports that turned out to be about something else, so they're only copied once.
    private var ignored: Set<String> = []

    func run(for projects: [CDTSavedProject]) async -> [Finding] {
        do {
            let devices = try await control.devices()
            var findings: [Finding] = []
            for device in devices {
                // Two devices of the same kind can't be told apart from here.
                let isOnlyOne = devices.count { $0.model == device.model } == 1
                if isOnlyOne { findings += await versions(of: projects, on: device) }
                await collectReports(for: projects, from: device)
            }
            return findings
        } catch {
            NSLog("Conduit couldn't look for devices: \(error)")
            return []
        }
    }

    private func versions(of projects: [CDTSavedProject], on device: CDTDeviceControl.Device) async -> [Finding] {
        var findings: [Finding] = []
        for project in projects {
            guard let build = project.build(for: device.platform) else { continue }
            do {
                let version = try await control.version(of: build.identifier, on: device)
                findings.append(Finding(project: project.id, model: device.model, version: version))
            } catch {
                NSLog("Conduit couldn't check \(project.name) on \(device.model): \(error)")
            }
        }
        return findings
    }

    // MARK: Crash reports

    private func collectReports(for projects: [CDTSavedProject], from device: CDTDeviceControl.Device) async {
        do {
            let paths = try await control.crashReports(on: device)
            for project in projects {
                guard let build = project.build(for: device.platform), let executable = build.executable
                else { continue }
                // The names end with the date, so sorting them puts the newest last.
                let reports = paths.filter { Self.name(of: $0).hasPrefix("\(executable)-") }
                    .filter { $0.hasSuffix(".\(CDTCrashReport.fileExtension)") }
                    .sorted { Self.name(of: $0) < Self.name(of: $1) }
                for path in reports.suffix(Self.mostReports) {
                    try await collect(path, of: build.identifier, for: project.id, from: device)
                }
            }
        } catch {
            NSLog("Conduit couldn't collect crash reports from \(device.model): \(error)")
        }
    }

    private func collect(
        _ path: String, of app: String, for project: UUID, from device: CDTDeviceControl.Device
    ) async throws {
        let name = Self.name(of: path)
        guard !ignored.contains(name), !CDTStorage.hasCrashReport(name, for: project) else { return }

        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let copied = folder.appending(path: name)
        try await control.copyCrashReport(path, from: device, to: copied)
        guard CDTCrashReport(file: copied)?.isAbout(app) == true else {
            ignored.insert(name)
            return
        }
        try await CDTCrashKeeper.keep(copied, for: project)
    }

    private static func name(of path: String) -> String { URL(filePath: path).lastPathComponent }
}
