import SwiftUI

/// A date and time, with words such as "Today" where they fit.
struct CDTDateText: View {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.doesRelativeDateFormatting = true
        return formatter
    }()

    let date: Date

    var body: some View { Text(verbatim: Self.formatter.string(from: date)) }
}
