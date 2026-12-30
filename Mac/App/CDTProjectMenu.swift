import SwiftUI

/// A project's schemes, when there's a choice, and a way to take it off the devices.
struct CDTProjectMenu: View {
    let project: CDTSavedProject
    let host: CDTHost

    var body: some View {
        Menu(project.name) {
            ForEach(project.builds, id: \.id) { build in
                Text(verbatim: text(for: build))
            }
            if !project.builds.isEmpty { Divider() }
            if project.schemes.count > 1 {
                Picker(selection: scheme) {
                    ForEach(project.schemes, id: \.self) { Text(verbatim: $0) }
                } label: {
                    EmptyView()
                }
                .pickerStyle(.inline)
                Divider()
            }
            Button("Show Crash Reports") { NSWorkspace.shared.open(CDTStorage.crashes(for: project.id)) }
                .disabled(host.crashes[project.id]?.isEmpty != false)
            Button("Remove") { host.remove(project.id) }
        }
    }

    /// Names the platform when there's more than one.
    private func text(for build: CDTBuild) -> String {
        let version = build.fullVersion.text
        return project.builds.count > 1 ? "\((build.platform ?? .iOS).name) \(version)" : version
    }

    private var scheme: Binding<String> {
        Binding { project.scheme } set: { host.choose(scheme: $0, for: project.id) }
    }
}
