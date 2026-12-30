extension CDTHost {
    /// The first step that's still to do. Nil when setup is finished.
    var setupStep: CDTSetupStep? {
        switch connection {
        case nil, .missing: .getTailscale
        case .off: .turnOnTailscale
        case .insecure: .turnOnHTTPS
        case .blocked: .getTailscaleOnDevice
        case .ready(let identity):
            if hasConnected {
                nil
            } else if !identity.hasDevice {
                .getTailscaleOnDevice
            } else {
                installer.hasInstalled ? .connect : .install
            }
        }
    }
}
