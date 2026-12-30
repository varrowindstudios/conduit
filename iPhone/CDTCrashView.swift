import SwiftUI

/// One crash report, ready to read or share.
struct CDTCrashView: View {
    let crash: CDTCrash
    let project: CDTProject
    let mac: CDTMac
    @State private var report: String?
    @State private var hasFailed = false

    var body: some View {
        ScrollView {
            if let report {
                Text(verbatim: report)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
        }
        .overlay {
            if hasFailed {
                CDTUnreachableView()
            } else if report == nil {
                ProgressView()
            }
        }
        .navigationTitle(Text(verbatim: crash.version.text))
        .toolbar {
            if let report { ShareLink(item: report) }
        }
        .task {
            report = await mac.report(of: crash, in: project)
            hasFailed = report == nil && !Task.isCancelled
        }
    }
}
