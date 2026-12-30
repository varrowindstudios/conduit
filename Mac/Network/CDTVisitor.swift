import Foundation

/// The device behind a request, as it introduces itself.
struct CDTVisitor {
    private static let longestModel = 32

    let id: UUID?
    let model: String?
    /// Devices that don't say so run iOS.
    let platform: CDTPlatform

    init(_ request: CDTHTTPRequest) {
        id = request.header(CDTAddress.deviceHeader).flatMap(UUID.init(uuidString:))
        model = request.header(CDTAddress.modelHeader).flatMap(Self.checkedModel)
        let platform = request.header(CDTAddress.platformHeader).flatMap(CDTPlatform.init(rawValue:))
        self.platform = platform.flatMap { CDTPlatform.installable.contains($0) ? $0 : nil } ?? .iOS
    }

    /// Only what looks like a model, because it's compared with the devices nearby.
    private static func checkedModel(_ model: String) -> String? {
        let isPlain = model.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == ",") }
        return isPlain && (1...longestModel).contains(model.count) ? model : nil
    }
}
