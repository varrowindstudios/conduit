import Foundation

/// What the background task keeps an eye on in a project.
enum CDTFollowedWork {
    case build(CDTAwaitedBuild)
    case upload(CDTUpload)

    func isRunning(in project: CDTProject) -> Bool {
        switch self {
        case .build: project.stage.isRunning
        case .upload(let upload): project.upload?.id == upload.id && project.upload?.isRunning == true
        }
    }

    func progress(in project: CDTProject) -> Double {
        switch self {
        case .build: project.progress ?? 0
        case .upload: project.upload?.progress ?? 0
        }
    }

    /// What's happening now.
    func step(in project: CDTProject) -> LocalizedStringResource {
        switch self {
        case .build: project.stage.title
        case .upload(let upload): (project.upload ?? upload).step.title
        }
    }

    /// How it ended. Nil when it was stopped, or replaced by something else.
    func ending(in project: CDTProject) -> LocalizedStringResource? {
        switch self {
        case .build(let awaited):
            guard awaited.hasEnded(as: project) else { return nil }
            if project.stage == .failed { return "The build failed." }
            // The Mac installs it by itself when the device is nearby.
            return project.copy == .latest ? CDTCopy.latest.title : "Ready to install"
        case .upload(let upload):
            return project.upload?.id == upload.id ? project.upload?.outcome?.title : nil
        }
    }
}
