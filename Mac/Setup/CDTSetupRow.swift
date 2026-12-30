import SwiftUI

/// A step's title, with what to do when it's the current one.
struct CDTSetupRow: View {
    private enum Metrics {
        static let spacing: CGFloat = 8
    }

    private enum Page {
        static let download = URL(string: "https://tailscale.com/download")!
        static let names = URL(string: "https://console.tailscale.com/admin/dns")!
    }

    let step: CDTSetupStep
    let isDone: Bool
    let isCurrent: Bool
    let address: CDTAddress?
    let installer: CDTPhoneInstaller
    @Environment(\.openURL) private var openURL

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: Metrics.spacing) {
                Text(step.title)
                    .font(.headline)
                    .foregroundStyle(isCurrent ? .primary : .secondary)
                if isCurrent {
                    Text(step.instructions)
                    action
                } else if step == .install, isDone, case .installed = installer.phase {
                    CDTInstalledNote()
                }
            }
        } icon: {
            if isDone {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Text(step.rawValue, format: .number)
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(isCurrent ? .primary : .secondary)
            }
        }
    }

    @ViewBuilder private var action: some View {
        switch step {
        case .getTailscale: Button("Download Tailscale") { openURL(Page.download) }
        case .turnOnTailscale:
            // Tailscale can also be installed without its app, and then there's nothing to open.
            if let app = CDTTailscale.app {
                Button("Open Tailscale") {
                    NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
                }
            }
        case .turnOnHTTPS: Button("Open DNS Page") { openURL(Page.names) }
        case .getTailscaleOnDevice: EmptyView()
        case .install: CDTInstallControls(installer: installer, address: address)
        case .connect: if let address { CDTConnectCode(address: address) }
        }
    }
}
