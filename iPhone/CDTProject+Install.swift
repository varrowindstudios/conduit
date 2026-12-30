import Foundation

extension CDTProject {
    /// Makes iOS ask for confirmation, then download and install the newest build by itself.
    func installLink(from mac: CDTAddress?) -> URL? {
        guard let manifest, manifest.host() == mac?.host,
              let address = manifest.absoluteString.addingPercentEncoding(withAllowedCharacters: .alphanumerics)
        else { return nil }
        return URL(string: "itms-services://?action=download-manifest&url=\(address)")
    }
}
