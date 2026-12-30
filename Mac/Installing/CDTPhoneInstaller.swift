import Foundation
import Observation

/// Puts Conduit on a device that's connected to this Mac.
@MainActor
@Observable
final class CDTPhoneInstaller {
    enum Phase {
        case idle
        case installing
        case installed
        case stopped(CDTInstallProblem)
    }

    private static let installedKey = "HasInstalled"
    private static let teamKey = "InstallTeam"

    private(set) var phase = Phase.idle
    /// Whether this Mac has ever put Conduit on a device.
    private(set) var hasInstalled = UserDefaults.standard.bool(forKey: CDTPhoneInstaller.installedKey)
    /// The devices that can answer now.
    private(set) var devices: [CDTDeviceControl.Device] = []
    var device: String?
    private(set) var teams: [CDTSigningTeam] = []
    /// Remembered, because another team would make a second copy of the app on the device.
    var team: String? = UserDefaults.standard.string(forKey: CDTPhoneInstaller.teamKey) {
        didSet { UserDefaults.standard.set(team, forKey: Self.teamKey) }
    }
    @ObservationIgnored private var job: Task<Void, Never>?

    var isInstalling: Bool {
        if case .installing = phase { true } else { false }
    }

    // MARK: Choices

    /// Devices come and go, so this is repeated while they're on screen.
    func loadDevices() async {
        guard !isInstalling else { return }
        do {
            let found = try await CDTDeviceControl().devices()
            // The choice has to stay what it was when the installation started.
            guard !isInstalling else { return }
            if devices != found { devices = found }
        } catch {
            devices = []
        }
        // The one on a cable is most likely meant.
        if !devices.contains(where: { $0.id == device }) {
            device = (devices.first(where: \.isWired) ?? devices.first)?.id
        }
    }

    /// Devices often keep the name they came with.
    func label(for device: CDTDeviceControl.Device) -> String {
        devices.count { $0.name == device.name } > 1 ? "\(device.name) (\(device.modelName))" : device.name
    }

    func loadTeams() {
        teams = CDTSigningTeam.all()
        if !teams.contains(where: { $0.id == team }) { team = teams.first?.id }
    }

    /// A free and a paid team of the same person have the same name.
    func label(for team: CDTSigningTeam) -> String {
        teams.count { $0.name == team.name } > 1 ? "\(team.name) (\(team.id))" : team.name
    }

    // MARK: Installing

    /// Forgets how the last installation went, for when its window opens again.
    func reset() {
        if !isInstalling { phase = .idle }
    }

    /// `link` connects the app to this Mac.
    func install(connectingWith link: URL?) {
        guard !isInstalling else { return }
        phase = .installing
        job = Task {
            let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Installing")
            defer { ProcessInfo.processInfo.endActivity(activity) }
            do {
                try await run(link)
                hasInstalled = true
                UserDefaults.standard.set(true, forKey: Self.installedKey)
                phase = .installed
            } catch is CancellationError {
                phase = .idle
            } catch let problem as CDTInstallProblem {
                phase = .stopped(problem)
            } catch {
                NSLog("Conduit couldn't install itself on a device: \(error)")
                phase = .stopped(.failed((error as? CDTBuildFailure)?.messages ?? []))
            }
        }
    }

    func finish() async { await job?.value }

    /// For when Conduit quits.
    func stop() async {
        job?.cancel()
        await finish()
    }

    private func run(_ link: URL?) async throws {
        guard CDTXcode.app != nil else { throw CDTInstallProblem.noXcode }
        loadTeams()
        guard let team = teams.first(where: { $0.id == team }) else { throw CDTInstallProblem.noTeam }
        // Looks again, because the device can be gone by now.
        guard let device = try await CDTDeviceControl().devices().first(where: { $0.id == device }) else {
            throw CDTInstallProblem.noDevice
        }
        guard device.hasDeveloperMode else { throw CDTInstallProblem.developerModeOff }
        let app = CDTPhoneApp(team: team)
        try await app.install(on: device)
        guard let link else { return }
        do {
            try await app.open(with: link, on: device)
        } catch {
            // It's locked, or its owner has to trust the team first. The app is installed all the same.
            NSLog("Conduit couldn't open itself on \(device.model): \(error)")
        }
    }
}
