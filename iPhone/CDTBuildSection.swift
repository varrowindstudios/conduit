import SwiftUI

/// What the newest build is, where it came from, and what's on this device.
struct CDTBuildSection: View {
    let build: CDTBuildDetails
    let installed: CDTVersion?

    var body: some View {
        Section("Latest Build") {
            LabeledContent("Version") { Text(verbatim: build.version.text) }
            if let date = build.date {
                LabeledContent("Built") { CDTDateText(date: date) }
            }
            if let source = build.source {
                if let branch = source.branch {
                    LabeledContent("Branch") { Text(verbatim: branch) }
                }
                LabeledContent("Commit") { Text(verbatim: source.commit).monospaced() }
                if source.hasChanges { Text("Uncommitted changes") }
            }
            if let installed {
                LabeledContent("On this device") { Text(verbatim: installed.text) }
            }
        }
    }
}
