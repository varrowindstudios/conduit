import SwiftUI

/// What to know once Conduit is on the device.
struct CDTInstalledNote: View {
    var body: some View {
        Text("""
            Conduit is installed. If it doesn't open, go to Settings > General > VPN & Device Management on your \
            device and trust your Apple account.
            """)
    }
}
