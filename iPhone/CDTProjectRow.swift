import SwiftUI

struct CDTProjectRow: View {
    let project: CDTProject

    var body: some View {
        LabeledContent {
            if project.isBusy { ProgressView() }
        } label: {
            Text(verbatim: project.name)
            if !details.isEmpty { Text(verbatim: details) }
        }
    }

    /// The newest version, and whether this device has it.
    private var details: String {
        [project.latest?.version.text, project.copy.map { String(localized: $0.title) }]
            .compactMap { $0 }.joined(separator: " · ")
    }
}
