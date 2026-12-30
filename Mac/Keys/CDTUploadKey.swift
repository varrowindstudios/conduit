import CryptoKit
import Foundation

/// A team key for App Store Connect. Uploads work with it when Xcode's own sign-in doesn't.
struct CDTUploadKey: Codable, Sendable {
    static let fileExtension = "p8"
    /// How App Store Connect names the file, followed by the key's ID.
    private static let filePrefix = "AuthKey_"

    let issuer: String
    let id: String
    /// The secret part, as it was in the file.
    let secret: String

    /// Nil when something is missing or can't be right.
    init?(issuer: String, id: String, secret: String) {
        let issuer = issuer.trimmingCharacters(in: .whitespacesAndNewlines)
        let id = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard UUID(uuidString: issuer) != nil, !id.isEmpty,
              id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }),
              (try? P256.Signing.PrivateKey(pemRepresentation: secret)) != nil
        else { return nil }
        self.issuer = issuer
        self.id = id
        self.secret = secret
    }

    /// The ID in a key file's name. Nil when the file has been renamed.
    static func id(from file: URL) -> String? {
        let name = file.deletingPathExtension().lastPathComponent
        return name.hasPrefix(filePrefix) ? String(name.dropFirst(filePrefix.count)) : nil
    }

    /// Xcode's tool only takes the key as a file, so it's written for as long as an upload lasts.
    func arguments(in folder: URL) throws -> [String] {
        let file = folder.appending(path: "\(Self.filePrefix)\(id).\(Self.fileExtension)")
        guard FileManager.default.createFile(
            atPath: file.path, contents: Data(secret.utf8), attributes: [.posixPermissions: 0o600]
        ) else { throw CocoaError(.fileWriteUnknown) }
        return [
            "-authenticationKeyPath", file.path, "-authenticationKeyID", id, "-authenticationKeyIssuerID", issuer
        ]
    }
}
