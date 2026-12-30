import SwiftUI

/// What Xcode reported when something failed.
struct CDTErrorSection: View {
    let title: LocalizedStringResource
    let errors: [String]

    var body: some View {
        Section {
            ForEach(errors, id: \.self) { error in
                Text(verbatim: error)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
            }
        } header: {
            Text(title)
        }
    }
}
