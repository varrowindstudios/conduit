/// How far this Mac is from being reachable by the iPhone.
enum CDTConnection: Equatable, Sendable {
    /// Tailscale isn't installed.
    case missing
    /// Tailscale isn't running, or nobody is signed in.
    case off
    /// The account doesn't have secure addresses, which iOS needs for installing apps.
    case insecure
    /// Everything seems right, but Conduit's address couldn't be shared.
    case blocked
    case ready(CDTTailscale.Identity)
}
