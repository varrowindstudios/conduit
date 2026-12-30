import Foundation

/// A crash report that someone shared to Conduit from Settings.
struct CDTSharedReport: Identifiable {
    private static let inbox = "Inbox"

    let id = UUID()
    let name: String
    let data: Data

    init?(file: URL) {
        guard let data = try? Data(contentsOf: file) else { return nil }
        self.data = data
        name = file.lastPathComponent
        // iOS leaves a copy here for the app, and never cleans it up.
        if file.deletingLastPathComponent().lastPathComponent == Self.inbox {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
