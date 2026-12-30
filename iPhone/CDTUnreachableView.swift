import SwiftUI

struct CDTUnreachableView: View {
    var body: some View {
        ContentUnavailableView(
            "Can't reach your Mac.", systemImage: "wifi.slash",
            description: Text("""
                Check that your Mac is awake and Tailscale is on for both devices, using the same account.
                """)
        )
        .background(.background)
    }
}
