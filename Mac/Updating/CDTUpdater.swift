import Combine
import Observation
import Sparkle

/// Finds and installs new versions of the Mac app.
@MainActor
@Observable
final class CDTUpdater: NSObject {
    private static let feedKey = "SUFeedURL"

    /// False while Sparkle is busy with an earlier check.
    private(set) var canCheck = false
    /// Set when a check that nobody asked for found something, until someone looks at it.
    private(set) var hasFoundUpdate = false

    let host: CDTHost
    @ObservationIgnored private lazy var controller = SPUStandardUpdaterController(
        startingUpdater: false, updaterDelegate: self, userDriverDelegate: self
    )
    @ObservationIgnored private var availability: AnyCancellable?

    /// Nil without an address for updates. Copies that people build themselves don't have one, because the official
    /// version would replace them.
    init?(host: CDTHost) {
        guard let feed = Bundle.main.object(forInfoDictionaryKey: Self.feedKey) as? String, !feed.isEmpty else {
            return nil
        }
        self.host = host
        super.init()
    }

    func start() {
        availability = controller.updater.publisher(for: \.canCheckForUpdates)
            .sink { [weak self] in self?.canCheck = $0 }
        controller.startUpdater()
    }

    /// Also brings an update that was found earlier to the front.
    func check() {
        controller.updater.checkForUpdates()
    }

    // MARK: Updates that were found

    func noteUpdate(isExpected: Bool) { hasFoundUpdate = !isExpected }

    func forgetUpdate() { hasFoundUpdate = false }
}
