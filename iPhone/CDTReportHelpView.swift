import SwiftUI

/// iOS keeps other apps' reports in Settings, so someone has to share them from there.
struct CDTReportHelpView: View {
    private static let steps: [LocalizedStringResource] = [
        "In Settings, open Privacy & Security > Analytics & Improvements > Analytics Data.",
        "Choose a report that starts with the app's name.",
        "Tap Share, then choose Conduit."
    ]

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(Array(Self.steps.enumerated()), id: \.offset) { index, step in
                Label { Text(step) } icon: { Text(index + 1, format: .number).monospacedDigit() }
            }
            .navigationTitle("Send Report to Mac")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
