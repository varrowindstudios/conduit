import SwiftUI

/// One step of a build or an upload.
struct CDTStepRow: View {
    enum Status {
        case done, current, waiting
    }

    let title: LocalizedStringResource
    let status: Status

    var body: some View {
        Label {
            Text(title)
                .foregroundStyle(status == .current ? .primary : .secondary)
        } icon: {
            if status == .current {
                ProgressView()
            } else {
                Image(systemName: status == .done ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(status == .done ? AnyShapeStyle(.green) : AnyShapeStyle(.tertiary))
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(status == .done ? .isSelected : [])
    }
}
