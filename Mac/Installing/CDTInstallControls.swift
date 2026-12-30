import SwiftUI

/// The button that puts Conduit on a device, with how it's going.
struct CDTInstallControls: View {
    private enum Metrics {
        static let spacing: CGFloat = 8
        static let mostLines = 8
    }

    /// Often enough that a device shows up soon after it's connected.
    private static let checkInterval = Duration.seconds(3)
    private static let xcodePage = URL(string: "https://apps.apple.com/app/xcode/id497799835")!

    @Bindable var installer: CDTPhoneInstaller
    let address: CDTAddress?
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.spacing) {
            if installer.devices.count > 1 {
                Picker("Device", selection: $installer.device) {
                    ForEach(installer.devices) { Text(verbatim: installer.label(for: $0)).tag(Optional($0.id)) }
                }
                .fixedSize()
                .disabled(installer.isInstalling)
            }
            if installer.teams.count > 1 {
                Picker("Team", selection: $installer.team) {
                    ForEach(installer.teams) { Text(verbatim: installer.label(for: $0)).tag(Optional($0.id)) }
                }
                .fixedSize()
                .disabled(installer.isInstalling)
            }
            if case .stopped(let problem) = installer.phase { explain(problem) }
            if installer.isInstalling {
                HStack {
                    ProgressView().controlSize(.small)
                    Text("Installing… This can take a few minutes.")
                }
            } else {
                Button("Install") { installer.install(connectingWith: address?.link) }
            }
        }
        .onAppear(perform: installer.loadTeams)
        .task {
            while !Task.isCancelled {
                await installer.loadDevices()
                try? await Task.sleep(for: Self.checkInterval)
            }
        }
    }

    @ViewBuilder private func explain(_ problem: CDTInstallProblem) -> some View {
        Text(problem.explanation)
        if !problem.details.isEmpty {
            Text(verbatim: problem.details.joined(separator: "\n"))
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(Metrics.mostLines)
                .textSelection(.enabled)
        }
        switch problem {
        case .noXcode: Button("Get Xcode") { openURL(Self.xcodePage) }
        case .noTeam:
            if let xcode = CDTXcode.app {
                Button("Open Xcode") {
                    NSWorkspace.shared.openApplication(at: xcode, configuration: NSWorkspace.OpenConfiguration())
                }
            }
        case .noDevice, .developerModeOff, .failed: EmptyView()
        }
    }
}
