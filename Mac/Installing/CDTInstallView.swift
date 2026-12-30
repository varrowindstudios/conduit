import SwiftUI

/// Puts Conduit on a device again, or on another one, once setup is finished.
struct CDTInstallView: View {
    static let window = "install"

    private enum Metrics {
        static let width: CGFloat = 420
        static let spacing: CGFloat = 16
        static let padding: CGFloat = 32
    }

    let installer: CDTPhoneInstaller
    let address: CDTAddress?

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.spacing) {
            if case .installed = installer.phase {
                CDTInstalledNote()
            } else {
                Text(CDTSetupStep.install.instructions)
                CDTInstallControls(installer: installer, address: address)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: Metrics.width, alignment: .leading)
        .padding(Metrics.padding)
        .onAppear(perform: installer.reset)
    }
}
