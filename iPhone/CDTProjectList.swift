import SwiftUI

/// The projects, beside the chosen one where there's room.
struct CDTProjectList: View {
    private enum Interval {
        static let busy = Duration.seconds(1.5)
        static let resting = Duration.seconds(5)
    }

    let mac: CDTMac
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.horizontalSizeClass) private var widthClass
    @State private var chosen: CDTProject.ID?
    /// A different Mac than the one in use, until someone agrees to switch.
    @State private var offered: CDTAddress?
    @State private var shared: CDTSharedReport?

    var body: some View {
        NavigationSplitView {
            List(mac.projects, selection: $chosen) { project in
                NavigationLink(value: project.id) {
                    CDTProjectRow(project: project)
                }
            }
            .overlay { if !isWide { CDTStatusView(mac: mac) } }
            .navigationTitle("Projects")
            .refreshable { await mac.start() }
        } detail: {
            if let project = mac.projects.first(where: { $0.id == chosen }) {
                NavigationStack {
                    CDTProjectView(project: project, mac: mac)
                }
                .id(project.id)
            } else if isWide {
                CDTStatusView(mac: mac)
            }
        }
        .onChange(of: Choices(projects: mac.projects.map(\.id), isWide: isWide), initial: true) { fillDetail($1) }
        .task(id: Watch(isActive: scenePhase == .active, address: mac.address)) { await watch() }
        .onChange(of: Installing(isActive: scenePhase == .active, projects: mac.toInstall), initial: true) {
            // iOS can only ask while the app is on screen. Its question makes the app inactive, so the next one waits.
            if $1.isActive, let link = mac.takeInstallLink() { openURL(link) }
        }
        .onOpenURL(perform: open)
        .sheet(item: $shared) { CDTReportView(report: $0, mac: mac) }
        .confirmationDialog(
            "Connect to a different Mac?", isPresented: isOffering, titleVisibility: .visible, presenting: offered
        ) { address in
            Button("Connect") { mac.connect(to: address) }
        } message: { address in
            Text(verbatim: address.host)
        }
    }

    // MARK: Choosing a project

    private struct Choices: Equatable {
        let projects: [CDTProject.ID]
        let isWide: Bool
    }

    private var isWide: Bool { widthClass == .regular }

    /// Side by side, there's always a project to show. In a single column, choosing one would skip the list.
    private func fillDetail(_ choices: Choices) {
        guard choices.isWide, !choices.projects.contains(where: { $0 == chosen }) else { return }
        chosen = choices.projects.first
    }

    // MARK: Keeping up with the Mac

    private struct Installing: Equatable {
        let isActive: Bool
        let projects: [CDTProject.ID]
    }

    private struct Watch: Equatable {
        let isActive: Bool
        let address: CDTAddress?
    }

    private func watch() async {
        guard scenePhase == .active else { return }
        await mac.start()
        while !Task.isCancelled {
            let isBusy = mac.projects.contains(where: \.isBusy)
            try? await Task.sleep(for: isBusy ? Interval.busy : Interval.resting)
            await mac.refresh()
        }
    }

    // MARK: Connecting

    private var isOffering: Binding<Bool> {
        Binding { offered != nil } set: { if !$0 { offered = nil } }
    }

    /// Either the code from the Mac, or a crash report shared from Settings.
    private func open(_ link: URL) {
        if link.isFileURL {
            shared = CDTSharedReport(file: link)
            return
        }
        guard let address = CDTAddress(link: link), address != mac.address else { return }
        if mac.address == nil { mac.connect(to: address) } else { offered = address }
    }
}
