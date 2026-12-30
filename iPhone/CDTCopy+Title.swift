import Foundation

extension CDTCopy {
    var title: LocalizedStringResource {
        switch self {
        case .latest: "Up to date"
        case .outdated: "Update available"
        }
    }
}
