import Foundation

/// The requests the Mac answers, relative to its address.
enum CDTPath {
    static let projects = "projects"
    static let networks = "networks"
    static let builds = "builds"
    static let build = "build"
    static let stop = "stop"
    static let upload = "upload"
    static let crashes = "crashes"
    static let reports = "reports"
    static let manifest = "manifest.plist"
    static let app = "App.ipa"
}
