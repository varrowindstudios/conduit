import SwiftUI

struct CDTCrashSection: View {
    let crashes: [CDTCrash]
    let project: CDTProject
    let mac: CDTMac
    @State private var isExplaining = false

    var body: some View {
        Section("Crashes") {
            ForEach(crashes) { crash in
                NavigationLink {
                    CDTCrashView(crash: crash, project: project, mac: mac)
                } label: {
                    LabeledContent { CDTDateText(date: crash.date) } label: { Text(verbatim: crash.version.text) }
                }
            }
            Button("Send Report to Mac") { isExplaining = true }
        }
        .sheet(isPresented: $isExplaining) { CDTReportHelpView() }
    }
}
