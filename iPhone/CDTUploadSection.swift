import SwiftUI

struct CDTUploadSection: View {
    let upload: CDTUpload

    var body: some View {
        switch upload.outcome {
        case nil:
            CDTStepsSection(
                titles: upload.steps.map(\.title), current: upload.steps.firstIndex(of: upload.step),
                progress: upload.progress
            )
        case .done: Section { CDTStepRow(title: CDTUpload.Outcome.done.title, status: .done) }
        case .failed: CDTErrorSection(title: CDTUpload.Outcome.failed.title, errors: upload.errors)
        }
    }
}
