import SwiftUI

@main
struct CDTConduitApp: App {
    @State private var mac = CDTMac()

    var body: some Scene {
        WindowGroup {
            CDTProjectList(mac: mac)
        }
    }
}
