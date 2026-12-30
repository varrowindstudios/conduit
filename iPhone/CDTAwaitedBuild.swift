import Foundation

/// A build that was started from this device, to be installed once it's done.
struct CDTAwaitedBuild: Codable, Hashable {
    let project: CDTProject.ID
    /// The newest build when this one started. Nil when it's the first.
    let previous: CDTBuildDetails.ID?

    init(_ project: CDTProject) {
        self.project = project.id
        previous = project.latest?.id
    }

    /// False for a build that was stopped, which leaves things as they were.
    func hasEnded(as project: CDTProject) -> Bool {
        project.stage == .failed || project.latest?.id != previous
    }
}
