import SwiftUI

struct CDTMenu: View {
    let host: CDTHost
    let updater: CDTUpdater?
    let chooseProjects: () -> Void
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        // The setup window explains everything else that can be missing.
        if host.connection == .off {
            Text("Turn on Tailscale to use Conduit")
            Divider()
        } else if host.identity != nil {
            Text("Ready for your devices")
            Divider()
        }
        ForEach(host.projects) { project in
            CDTProjectMenu(project: project, host: host)
        }
        ForEach(host.adding, id: \.self) { url in
            Text(verbatim: url.deletingPathExtension().lastPathComponent)
        }
        Button("Add Project…", action: chooseProjects)
        Divider()
        if host.setupStep == nil {
            Button("Connect Device…") { open(CDTConnectView.window) }
        } else {
            Button("Set Up Conduit…") { open(CDTSetupView.window) }
        }
        // The setup window installs it the first time.
        if host.setupStep == nil || host.setupStep == .connect {
            Button("Install on Device…") { open(CDTInstallView.window) }
        }
        Button("App Store Connect Key…") { open(CDTKeyView.window) }
        CDTLoginToggle()
        Divider()
        if let updater {
            Button(updater.hasFoundUpdate ? "Update Available…" : "Check for Updates…", action: updater.check)
                .disabled(!updater.canCheck)
            Divider()
        }
        Button("Quit Conduit") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func open(_ window: String) {
        NSApp.activate()
        openWindow(id: window)
    }
}
