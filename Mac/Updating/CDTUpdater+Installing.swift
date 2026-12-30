import Sparkle

extension CDTUpdater: SPUUpdaterDelegate {
    /// Installing quits Conduit, which would stop a build. Sparkle's window stays open meanwhile.
    func updater(
        _ updater: SPUUpdater, shouldPostponeRelaunchForUpdate item: SUAppcastItem,
        untilInvokingBlock installHandler: @escaping () -> Void
    ) -> Bool {
        guard host.isWorking else { return false }
        Task {
            await host.finishWork()
            installHandler()
        }
        return true
    }
}
