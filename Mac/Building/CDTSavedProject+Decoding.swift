import Foundation

extension CDTSavedProject {
    /// Conduit used to keep only one build, for iOS.
    private enum EarlierKeys: String, CodingKey {
        case build
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        url = try values.decode(URL.self, forKey: .url)
        schemes = try values.decode([String].self, forKey: .schemes)
        scheme = try values.decode(String.self, forKey: .scheme)
        downloads = try values.decodeIfPresent([UUID: UUID].self, forKey: .downloads)
        installed = try values.decodeIfPresent([UUID: CDTVersion].self, forKey: .installed)
        platforms = try values.decodeIfPresent([CDTPlatform].self, forKey: .platforms)
        uploadPace = try values.decodeIfPresent(TimeInterval.self, forKey: .uploadPace)
        if let builds = try values.decodeIfPresent([CDTBuild].self, forKey: .builds) {
            self.builds = builds
        } else {
            let earlier = try decoder.container(keyedBy: EarlierKeys.self)
            builds = try [earlier.decodeIfPresent(CDTBuild.self, forKey: .build)].compactMap { $0 }
        }
    }
}
