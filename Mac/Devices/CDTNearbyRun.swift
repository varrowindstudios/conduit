import Foundation

/// Installs a finished build on a device nearby and opens it, the way Xcode does.
struct CDTNearbyRun {
    private static let unzip = URL(filePath: "/usr/bin/ditto")

    private let control = CDTDeviceControl()

    /// False when the device isn't nearby or refuses. Then it can still install the build by itself.
    func run(_ build: CDTBuild, on model: String) async -> Bool {
        do {
            let matches = try await control.devices().filter { $0.model == model }
            // Two devices of the same kind can't be told apart from here.
            guard matches.count == 1, let device = matches.first else { return false }
            try await install(build, on: device)
            await open(build, on: device)
            return true
        } catch {
            NSLog("Conduit couldn't install \(build.title) on \(model): \(error)")
            return false
        }
    }

    private func install(_ build: CDTBuild, on device: CDTDeviceControl.Device) async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = CDTStorage.app(for: build.id)
        _ = try await CDTCommand(program: Self.unzip, arguments: ["-x", "-k", file.path, folder.path]).output()
        let contents = try FileManager.default.contentsOfDirectory(
            at: folder.appending(path: "Payload"), includingPropertiesForKeys: nil
        )
        guard let app = contents.first(where: { $0.pathExtension == "app" }) else {
            throw CocoaError(.fileNoSuchFile)
        }
        try await control.install(app, on: device)
    }

    /// A locked device installs the app but doesn't open it, which isn't a reason to install it again.
    private func open(_ build: CDTBuild, on device: CDTDeviceControl.Device) async {
        do {
            try await control.open(build.identifier, on: device)
        } catch {
            NSLog("Conduit couldn't open \(build.title) on \(device.model): \(error)")
        }
    }
}
