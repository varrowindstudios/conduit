import Foundation
import Security

/// A developer team that Xcode can sign with on this Mac.
struct CDTSigningTeam: Identifiable, Hashable, Sendable {
    let id: String
    let name: String

    /// Xcode's certificates for running apps on a device are all named this way.
    private static let certificatePrefix = "Apple Development"

    /// The teams with a valid development certificate in the keychain. One can have several certificates.
    static func all() -> [CDTSigningTeam] {
        let query: [CFString: Any] = [
            kSecClass: kSecClassIdentity, kSecMatchLimit: kSecMatchLimitAll, kSecReturnRef: true,
            // Null stands for today.
            kSecMatchValidOnDate: kCFNull as Any
        ]
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess,
              let identities = found as? [SecIdentity]
        else { return [] }
        return Set(identities.compactMap(team))
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private static func team(of identity: SecIdentity) -> CDTSigningTeam? {
        var certificate: SecCertificate?
        guard SecIdentityCopyCertificate(identity, &certificate) == errSecSuccess, let certificate,
              let summary = SecCertificateCopySubjectSummary(certificate) as String?,
              summary.hasPrefix(certificatePrefix)
        else { return nil }
        let subject = subject(of: certificate)
        guard let id = subject[kSecOIDOrganizationalUnitName as String] else { return nil }
        return CDTSigningTeam(id: id, name: subject[kSecOIDOrganizationName as String] ?? id)
    }

    /// Who the certificate belongs to. Apple puts the team's ID in the organizational unit.
    private static func subject(of certificate: SecCertificate) -> [String: String] {
        let key = kSecOIDX509V1SubjectName
        let values = SecCertificateCopyValues(certificate, [key] as CFArray, nil) as? [CFString: [CFString: Any]]
        let entries = values?[key]?[kSecPropertyKeyValue] as? [[CFString: Any]] ?? []
        return entries.reduce(into: [:]) { subject, entry in
            guard let label = entry[kSecPropertyKeyLabel] as? String else { return }
            subject[label] = entry[kSecPropertyKeyValue] as? String
        }
    }
}
