import SwiftUI

/// Connects another iPhone once setup is finished.
struct CDTConnectView: View {
    static let window = "connect"

    private enum Metrics {
        static let spacing: CGFloat = 20
        static let padding: CGFloat = 32
    }

    let address: CDTAddress?

    var body: some View {
        VStack(spacing: Metrics.spacing) {
            if let address {
                CDTConnectCode(address: address)
                Text(CDTSetupStep.connect.instructions)
            } else {
                Text("Turn on Tailscale to use Conduit")
            }
        }
        .padding(Metrics.padding)
    }
}
