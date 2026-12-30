import SwiftUI

/// Asks what to archive a project for before it's uploaded.
struct CDTUploadView: View {
    private enum Metrics {
        static let padding: CGFloat = 20
        /// Keeps the button from stretching across an iPad.
        static let widestButton: CGFloat = 400
    }

    let platforms: [CDTPlatform]
    let upload: ([CDTPlatform]) -> Void
    @State private var chosen: Set<CDTPlatform>
    @Environment(\.dismiss) private var dismiss

    init(platforms: [CDTPlatform], upload: @escaping ([CDTPlatform]) -> Void) {
        self.platforms = platforms
        self.upload = upload
        // With only one there's nothing to choose.
        _chosen = State(initialValue: platforms.count == 1 ? Set(platforms) : [])
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Choose platforms:") {
                    ForEach(platforms, id: \.self) { platform in
                        Toggle(isOn: isChosen(platform)) { Text(verbatim: platform.name) }
                    }
                }
            }
            .navigationTitle("Upload to TestFlight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) { button }
        }
        .presentationDetents([.medium, .large])
    }

    private var button: some View {
        Button {
            upload(platforms.filter(chosen.contains))
            dismiss()
        } label: {
            Text("Archive and Upload").frame(maxWidth: .infinity)
        }
        .prominentButton()
        .controlSize(.extraLarge)
        .disabled(chosen.isEmpty)
        .frame(maxWidth: Metrics.widestButton)
        .padding(Metrics.padding)
    }

    private func isChosen(_ platform: CDTPlatform) -> Binding<Bool> {
        Binding { chosen.contains(platform) } set: {
            if $0 { chosen.insert(platform) } else { chosen.remove(platform) }
        }
    }
}
