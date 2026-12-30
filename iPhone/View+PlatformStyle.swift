import SwiftUI

/// visionOS has its own look for buttons and bars, and doesn't offer Liquid Glass.
extension View {
    func prominentButton() -> some View {
        #if os(visionOS)
        buttonStyle(.borderedProminent)
        #else
        buttonStyle(.glassProminent)
        #endif
    }

    func secondaryButton() -> some View {
        #if os(visionOS)
        buttonStyle(.bordered)
        #else
        buttonStyle(.glass)
        #endif
    }

    /// Keeps controls in reach below a list: under the window on visionOS, over the end of the list elsewhere.
    func bottomControls(@ViewBuilder _ controls: () -> some View) -> some View {
        #if os(visionOS)
        ornament(attachmentAnchor: .scene(.bottom), contentAlignment: .top) {
            controls().fixedSize().glassBackgroundEffect()
        }
        #else
        safeAreaBar(edge: .bottom, content: controls)
            .scrollEdgeEffectStyle(.hard, for: .bottom)
        #endif
    }
}
