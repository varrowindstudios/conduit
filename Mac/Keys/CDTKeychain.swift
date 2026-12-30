import Foundation
import Security

/// Keeps the App Store Connect key in this Mac's keychain. It's never sent anywhere but to Xcode's tool.
enum CDTKeychain {
    struct Failure: Error {
        let status: OSStatus
    }

    private static let item: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword,
        kSecAttrService: "\(Bundle.main.bundleIdentifier!).upload-key"
    ]
    private static let label = "Conduit: App Store Connect Key"

    /// Doesn't read the key itself.
    static var hasKey: Bool { SecItemCopyMatching(item as CFDictionary, nil) == errSecSuccess }

    /// Nil when there isn't one.
    static func key() throws -> CDTUploadKey? {
        var found: CFTypeRef?
        let query = item.merging([kSecReturnData: true]) { $1 }
        let status = SecItemCopyMatching(query as CFDictionary, &found)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = found as? Data else { throw Failure(status: status) }
        return try JSONDecoder().decode(CDTUploadKey.self, from: data)
    }

    static func save(_ key: CDTUploadKey) throws {
        try remove()
        let new = item.merging([kSecAttrLabel: label, kSecValueData: try JSONEncoder().encode(key)]) { $1 }
        let status = SecItemAdd(new as CFDictionary, nil)
        guard status == errSecSuccess else { throw Failure(status: status) }
    }

    static func remove() throws {
        let status = SecItemDelete(item as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure(status: status) }
    }
}
