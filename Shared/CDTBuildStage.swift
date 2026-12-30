import Foundation

/// How far a project's build has got.
enum CDTBuildStage: String, Codable, CaseIterable, Sendable {
    case idle, building, preparing, ready, failed

    /// The stages a build goes through, in order.
    static let steps: [CDTBuildStage] = [.building, .preparing]

    var isRunning: Bool { Self.steps.contains(self) }
}
