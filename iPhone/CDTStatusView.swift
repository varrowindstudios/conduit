import SwiftUI

/// Explains an empty list.
struct CDTStatusView: View {
    let mac: CDTMac

    private var instructions: LocalizedStringKey {
        #if os(visionOS)
        "Choose Install on Device… in Conduit on your Mac. Conduit then opens here, already connected."
        #else
        "Choose Connect Device… in Conduit on your Mac, then scan the code."
        #endif
    }

    var body: some View {
        if mac.address == nil {
            ContentUnavailableView(
                "Connect to Your Mac", systemImage: "qrcode.viewfinder",
                description: Text(instructions)
            )
        } else if mac.isWaking {
            ProgressView("Waking your Mac…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.background)
        } else if !mac.isReachable {
            CDTUnreachableView()
        } else if !mac.hasAnswered {
            ProgressView()
        } else if mac.projects.isEmpty {
            ContentUnavailableView(
                "No Projects", systemImage: "hammer",
                description: Text("Choose Add Project… in Conduit on your Mac.")
            )
        }
    }
}
