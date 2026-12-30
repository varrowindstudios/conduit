import Foundation

extension CDTUploadStep {
    var title: LocalizedStringResource {
        switch kind {
        case .archiving: "Archiving for \(platform.name)"
        case .uploading: "Uploading for \(platform.name)"
        }
    }
}
