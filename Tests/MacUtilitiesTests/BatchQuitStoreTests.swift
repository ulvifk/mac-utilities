import Testing
@testable import MacUtilities

final class BatchQuitStoreTests {
    private let defaults = TestDefaults()
    private let store: BatchQuitStore

    init() {
        store = BatchQuitStore(defaults: defaults.buildUserDefaults())
        store.setListed("test.listed", true)
    }

    deinit {
        defaults.remove()
    }

    @Test(arguments: [(false, "test.listed", true), (false, "test.other", false), (true, "test.listed", false), (true, "test.other", true)])
    func theModePicksTheListedOrTheUnlistedApps(quitsUnlistedApps: Bool, bundleIdentifier: String, expected: Bool) {
        store.setQuitsUnlistedApps(quitsUnlistedApps)

        #expect(store.isBatchQuitTarget(bundleIdentifier) == expected)
    }

    /// Finder, even when listed by hand, and an app without a bundle identifier.
    @Test(arguments: [false, true], ["com.apple.finder", nil])
    func someAppsAreNeverTargets(quitsUnlistedApps: Bool, bundleIdentifier: String?) {
        store.setQuitsUnlistedApps(quitsUnlistedApps)
        if !quitsUnlistedApps {
            store.setListed("com.apple.finder", true)
        }

        #expect(!store.isBatchQuitTarget(bundleIdentifier))
    }
}
