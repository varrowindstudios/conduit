import Foundation

extension CDTBuildStage {
    var title: LocalizedStringResource {
        switch self {
        case .building: "Building"
        default: "Preparing to install"
        }
    }
}
