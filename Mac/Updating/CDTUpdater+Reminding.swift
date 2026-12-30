import Sparkle

/// Sparkle opens its window behind the others when nobody asked for a check, so the menu mentions the update too.
extension CDTUpdater: @preconcurrency SPUStandardUserDriverDelegate {
    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState
    ) {
        noteUpdate(isExpected: state.userInitiated)
    }

    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) { forgetUpdate() }

    func standardUserDriverWillFinishUpdateSession() { forgetUpdate() }
}
