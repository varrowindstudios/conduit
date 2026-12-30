import SwiftUI

/// Sends a shared crash report to the Mac and says how that went.
struct CDTReportView: View {
    let report: CDTSharedReport
    let mac: CDTMac
    @State private var result: CDTReportResult?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { dismiss() }
                    }
                }
        }
        .presentationDetents([.medium])
        .task { result = await mac.send(report) }
    }

    @ViewBuilder private var content: some View {
        switch result {
        case nil:
            if mac.isWaking { ProgressView("Waking your Mac…") } else { ProgressView("Sending report…") }
        case .sent:
            ContentUnavailableView("Report sent to your Mac.", systemImage: "checkmark.circle")
        case .unknownApp:
            ContentUnavailableView(
                "This report isn't from one of your projects.", systemImage: "questionmark.app"
            )
        case .unreachable:
            CDTUnreachableView()
        }
    }
}
