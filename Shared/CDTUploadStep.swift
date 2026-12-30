/// One step of an upload to TestFlight. They are repeated for each platform.
struct CDTUploadStep: Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case archiving, uploading
    }

    let kind: Kind
    let platform: CDTPlatform

    static func steps(for platforms: [CDTPlatform]) -> [CDTUploadStep] {
        platforms.flatMap {
            [CDTUploadStep(kind: .archiving, platform: $0), CDTUploadStep(kind: .uploading, platform: $0)]
        }
    }
}
