import Foundation

/// A project as the Mac describes it to the iPhone.
struct CDTProject: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    let name: String
    let stage: CDTBuildStage
    /// How much of the running build is done, from 0 to 1, going by how long the last one took.
    let progress: Double?
    /// What Xcode reported when the build failed.
    let errors: [String]
    /// The newest finished build. It stays while another one is made or fails.
    let latest: CDTBuildDetails?
    /// Where iOS finds that build.
    let manifest: URL?
    /// Nil until the device that asks has downloaded a build.
    let copy: CDTCopy?
    /// The version on the device that asks.
    let installed: CDTVersion?
    /// Newest first.
    let crashes: [CDTCrash]?
    /// What it can be uploaded to TestFlight for. Nil until Xcode has said so.
    let platforms: [CDTPlatform]?
    /// The upload that's running, or how the last one ended.
    let upload: CDTUpload?

    /// The Mac does one thing at a time for each project.
    var isBusy: Bool { stage.isRunning || upload?.isRunning == true }
}
