import CoreImage.CIFilterBuiltins
import SwiftUI

/// The code that hands this Mac's address to the iPhone.
struct CDTConnectCode: View {
    private enum Metrics {
        static let size: CGFloat = 240
        static let padding: CGFloat = 16
        static let cornerRadius: CGFloat = 16
    }

    let address: CDTAddress

    var body: some View {
        if let code = Self.code(for: address.link) {
            Image(decorative: code, scale: 1)
                .interpolation(.none)
                .resizable()
                .frame(width: Metrics.size, height: Metrics.size)
                .padding(Metrics.padding)
                // Cameras need dark on light, also in Dark Mode.
                .background(.white, in: .rect(cornerRadius: Metrics.cornerRadius))
                .accessibilityElement()
                .accessibilityLabel("Code to scan with your iOS device")
        }
    }

    private static func code(for link: URL) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(link.absoluteString.utf8)
        guard let image = filter.outputImage else { return nil }
        return CIContext().createCGImage(image, from: image.extent)
    }
}
