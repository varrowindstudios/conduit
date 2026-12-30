import SwiftUI

/// The steps of a build or an upload, and how far it is.
struct CDTStepsSection: View {
    let titles: [LocalizedStringResource]
    /// The place of the step that's under way. Nil when all are done.
    let current: Int?
    let progress: Double?

    var body: some View {
        Section {
            // Some steps take minutes without any news from Xcode, which looks stuck without this.
            if let progress { ProgressView(value: progress).animation(.default, value: progress) }
            ForEach(Array(titles.enumerated()), id: \.offset) { place, title in
                CDTStepRow(title: title, status: status(of: place))
            }
        }
    }

    private func status(of place: Int) -> CDTStepRow.Status {
        guard let current, place >= current else { return .done }
        return place == current ? .current : .waiting
    }
}
