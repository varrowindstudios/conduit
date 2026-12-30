import Foundation

/// An upload to TestFlight, running or ended.
struct CDTUpload: Codable, Identifiable, Hashable, Sendable {
    enum Outcome: String, Codable, Sendable {
        case done, failed
    }

    let id: UUID
    let platforms: [CDTPlatform]
    var step: CDTUploadStep
    /// Nil while it's running.
    var outcome: Outcome?
    /// What Xcode reported when it failed.
    var errors: [String] = []
    /// How much is done, from 0 to 1, going by how long the last one took.
    var progress: Double?

    var isRunning: Bool { outcome == nil }
    var steps: [CDTUploadStep] { CDTUploadStep.steps(for: platforms) }
}
