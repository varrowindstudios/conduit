import SwiftUI
import UniformTypeIdentifiers

/// Adds or removes the key that uploads use.
struct CDTKeyView: View {
    static let window = "key"

    private enum Metrics {
        static let width: CGFloat = 420
        static let spacing: CGFloat = 16
        static let padding: CGFloat = 32
    }

    private static let page = URL(string: "https://appstoreconnect.apple.com/access/integrations/api")!
    private static let fileTypes = [UTType(filenameExtension: CDTUploadKey.fileExtension) ?? .data]

    @State private var hasKey = CDTKeychain.hasKey
    @State private var issuer = ""
    @State private var id = ""
    @State private var file: URL?
    @State private var secret = ""
    @State private var isChoosing = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.spacing) {
            if hasKey {
                Label("Key added", systemImage: "checkmark.circle.fill")
                Button("Remove Key", action: remove)
            } else {
                Text("""
                    Conduit uses this key to upload to TestFlight. Create a team key with the Admin role in App Store \
                    Connect.
                    """)
                Button("Open App Store Connect") { openURL(Self.page) }
                TextField("Issuer ID", text: $issuer)
                TextField("Key ID", text: $id)
                HStack {
                    Button("Choose Key File…") { isChoosing = true }
                    if let file { Text(verbatim: file.lastPathComponent).foregroundStyle(.secondary) }
                }
                Button("Save", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(key == nil)
            }
        }
        .textFieldStyle(.roundedBorder)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: Metrics.width, alignment: .leading)
        .padding(Metrics.padding)
        .fileImporter(isPresented: $isChoosing, allowedContentTypes: Self.fileTypes) { read($0) }
        .onDisappear(perform: clear)
    }

    /// Nil until everything is filled in and makes sense.
    private var key: CDTUploadKey? { CDTUploadKey(issuer: issuer, id: id, secret: secret) }

    // MARK: Actions

    private func read(_ choice: Result<URL, Error>) {
        do {
            let url = try choice.get()
            secret = try String(contentsOf: url, encoding: .utf8)
            file = url
            if let found = CDTUploadKey.id(from: url) { id = found }
        } catch {
            NSLog("Conduit couldn't read the key file: \(error)")
        }
    }

    private func save() {
        guard let key else { return }
        do {
            try CDTKeychain.save(key)
            clear()
        } catch {
            NSLog("Conduit couldn't save the key: \(error)")
        }
        hasKey = CDTKeychain.hasKey
    }

    private func remove() {
        do {
            try CDTKeychain.remove()
        } catch {
            NSLog("Conduit couldn't remove the key: \(error)")
        }
        hasKey = CDTKeychain.hasKey
    }

    /// The secret shouldn't stay in memory longer than needed.
    private func clear() {
        issuer = ""
        id = ""
        secret = ""
        file = nil
    }
}
