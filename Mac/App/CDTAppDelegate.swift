import AppKit

@MainActor
final class CDTAppDelegate: NSObject, NSApplicationDelegate {
    let host: CDTHost
    let updater: CDTUpdater?

    override init() {
        host = CDTHost()
        updater = CDTUpdater(host: host)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        host.start()
        updater?.start()
    }

    /// Projects dropped on the app or opened with it.
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.isFileURL { add(url) }
    }

    /// Turns the private address off before quitting.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task {
            await host.shutDown()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    // MARK: Adding projects

    func chooseProjects() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = CDTProjectType.all
        panel.allowsMultipleSelection = true
        NSApp.activate()
        guard panel.runModal() == .OK else { return }
        panel.urls.forEach(add)
    }

    private func add(_ url: URL) {
        Task {
            do {
                try await host.add(url)
            } catch {
                explain(error, project: url.deletingPathExtension().lastPathComponent)
            }
        }
    }

    private func explain(_ error: Error, project: String) {
        let alert = NSAlert()
        if case CDTHost.AddProblem.noApp = error {
            alert.messageText = String(localized: "“\(project)” doesn't make an iOS or visionOS app.")
        } else {
            alert.messageText = String(localized: "Xcode couldn't read “\(project)”.")
        }
        NSApp.activate()
        alert.runModal()
    }
}
