import SwiftUI

@main
struct CDTMacApp: App {
    @NSApplicationDelegateAdaptor private var delegate: CDTAppDelegate

    var body: some Scene {
        MenuBarExtra("Conduit", image: "MenuBarIcon") {
            CDTMenu(host: delegate.host, updater: delegate.updater, chooseProjects: delegate.chooseProjects)
        }
        Window("Set Up Conduit", id: CDTSetupView.window) {
            CDTSetupView(host: delegate.host)
        }
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        Window("Connect Device", id: CDTConnectView.window) {
            CDTConnectView(address: delegate.host.identity?.address)
        }
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        Window("Install on Device", id: CDTInstallView.window) {
            CDTInstallView(installer: delegate.host.installer, address: delegate.host.identity?.address)
        }
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        Window("App Store Connect Key", id: CDTKeyView.window) {
            CDTKeyView()
        }
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
    }
}
