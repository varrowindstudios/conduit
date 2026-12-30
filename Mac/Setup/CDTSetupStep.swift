import Foundation

/// What has to be done before a device can use this Mac, in order.
enum CDTSetupStep: Int, CaseIterable {
    case getTailscale = 1
    case turnOnTailscale
    case turnOnHTTPS
    case getTailscaleOnDevice
    case install
    case connect

    var title: LocalizedStringResource {
        switch self {
        case .getTailscale: "Get Tailscale"
        case .turnOnTailscale: "Turn On Tailscale"
        case .turnOnHTTPS: "Turn On HTTPS"
        case .getTailscaleOnDevice: "Get Tailscale on Your Device"
        case .install: "Install Conduit on Your Device"
        case .connect: "Connect Your Device"
        }
    }

    var instructions: LocalizedStringResource {
        switch self {
        case .getTailscale: "Install Tailscale on this Mac."
        case .turnOnTailscale: "Open Tailscale and sign in, or create an account."
        case .turnOnHTTPS:
            """
            On Tailscale's DNS page, turn on MagicDNS if it's off, then click Enable HTTPS. This Mac's Tailscale name \
            will appear in a public list, so rename it first if it's private.
            """
        case .getTailscaleOnDevice: "Install Tailscale from the App Store and sign in with the same account."
        case .install:
            """
            Connect your iOS device to this Mac with a cable, or pair your Vision Pro with Xcode. Xcode builds the app \
            and signs it with your Apple account.
            """
        case .connect:
            """
            Scan this with your iOS device's camera. To connect Vision Pro, choose Install on Device… in Conduit's \
            menu.
            """
        }
    }
}
