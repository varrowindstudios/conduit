import SwiftUI

/// Walks someone through connecting their devices. Steps check themselves off as they're done.
struct CDTSetupView: View {
    static let window = "setup"

    private enum Metrics {
        static let width: CGFloat = 420
        static let spacing: CGFloat = 20
        static let textSpacing: CGFloat = 6
        static let padding: CGFloat = 32
    }

    /// Often enough that a step seems to check itself off.
    private static let checkInterval = Duration.seconds(3)

    let host: CDTHost
    @State private var isRetrying = false

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.spacing) {
            VStack(alignment: .leading, spacing: Metrics.textSpacing) {
                Text("Set Up Conduit").font(.title2.bold())
                Text("""
                    Conduit uses Tailscale, a free app for personal use, to connect your devices and Mac \
                    privately from anywhere.
                    """)
                .foregroundStyle(.secondary)
            }
            ForEach(CDTSetupStep.allCases, id: \.self) { step in
                CDTSetupRow(
                    step: step, isDone: isDone(step), isCurrent: step == current, address: host.identity?.address,
                    installer: host.installer
                )
            }
            if host.connection == .blocked { problem }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: Metrics.width, alignment: .leading)
        .padding(Metrics.padding)
        .task {
            while !Task.isCancelled {
                await host.checkConnection()
                try? await Task.sleep(for: Self.checkInterval)
            }
        }
    }

    private var problem: some View {
        VStack(alignment: .leading, spacing: Metrics.textSpacing) {
            Text("Conduit couldn't connect through Tailscale. Quit and reopen Tailscale, then try again.")
            Button("Try Again") {
                isRetrying = true
                Task {
                    await host.checkConnection()
                    isRetrying = false
                }
            }
            .disabled(isRetrying)
        }
    }

    // MARK: Steps

    /// The step to explain. None until the first check is done, or while there's a problem to solve first.
    private var current: CDTSetupStep? {
        host.connection == nil || host.connection == .blocked ? nil : host.setupStep
    }

    private func isDone(_ step: CDTSetupStep) -> Bool {
        guard let next = host.setupStep else { return true }
        return step.rawValue < next.rawValue
    }
}
