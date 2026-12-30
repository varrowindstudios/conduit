import Foundation

extension CDTUpload.Outcome {
    var title: LocalizedStringResource {
        switch self {
        case .done: "Uploaded to TestFlight"
        case .failed: "The upload failed."
        }
    }
}
