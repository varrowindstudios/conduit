import SwiftUI

struct CDTProjectView: View {
    private enum Metrics {
        static let padding: CGFloat = 20
        static let spacing: CGFloat = 12
        /// Keeps the button from stretching across an iPad.
        static let widestButton: CGFloat = 400
    }

    let project: CDTProject
    let mac: CDTMac
    /// True until the Mac answers a tap, so a second tap can't do anything.
    @State private var isAsking = false
    @State private var isChoosing = false

    var body: some View {
        List {
            if let upload = project.upload {
                CDTUploadSection(upload: upload)
            } else if project.stage == .failed {
                CDTErrorSection(title: "The build failed.", errors: project.errors)
            } else if project.stage != .idle {
                CDTStepsSection(
                    titles: CDTBuildStage.steps.map(\.title),
                    current: CDTBuildStage.steps.firstIndex(of: project.stage),
                    progress: project.progress
                )
            }
            if let latest = project.latest {
                CDTBuildSection(build: latest, installed: project.installed)
                CDTCrashSection(crashes: project.crashes ?? [], project: project, mac: mac)
            }
            if mac.isWaking {
                Text("Waking your Mac…")
                    .foregroundStyle(.secondary)
            } else if !mac.isReachable {
                Text("""
                    Can't reach your Mac. Check that your Mac is awake and Tailscale is on for both devices, using the \
                    same account.
                    """)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(Text(verbatim: project.name))
        .bottomControls { buttons }
        .sensoryFeedback(.success, trigger: project.latest?.id) { $1 != nil }
        .sensoryFeedback(.error, trigger: project.stage) { $1 == .failed }
        .sensoryFeedback(trigger: project.upload?.outcome) {
            switch $1 {
            case .done: .success
            case .failed: .error
            case nil: nil
            }
        }
        .sheet(isPresented: $isChoosing) {
            CDTUploadView(platforms: project.platforms ?? []) { platforms in
                ask { await mac.upload($0, for: platforms) }
            }
        }
    }

    /// Side by side under a window, which is wide, and one above the other elsewhere.
    private var arrangement: AnyLayout {
        #if os(visionOS)
        AnyLayout(HStackLayout(spacing: Metrics.spacing))
        #else
        AnyLayout(VStackLayout(spacing: Metrics.spacing))
        #endif
    }

    private var buttons: some View {
        arrangement {
            if project.isBusy {
                Button { ask(mac.stop) } label: {
                    Text(project.stage.isRunning ? "Stop Build" : "Stop Upload").frame(maxWidth: .infinity)
                }
                .prominentButton()
                .tint(.red)
            } else {
                Button { ask(mac.build) } label: { label("Run", detail: "Build and install on this device") }
                    .prominentButton()
                if project.platforms?.isEmpty == false {
                    Button { isChoosing = true } label: { label("Archive", detail: "Upload to TestFlight") }
                        .secondaryButton()
                }
            }
        }
        .controlSize(.extraLarge)
        .disabled(isAsking)
        .frame(maxWidth: Metrics.widestButton)
        .padding(Metrics.padding)
    }

    private func label(_ title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        VStack {
            Text(title)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func ask(_ action: @escaping (CDTProject) async -> Void) {
        isAsking = true
        Task {
            await action(project)
            isAsking = false
        }
    }
}
