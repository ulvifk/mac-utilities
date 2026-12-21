import Darwin
import Foundation
import Testing
@testable import MacUtilities

@Suite(.serialized)
final class HotkeyBindingsStoreTests {
    private let configDirectory: URL
    private let originalConfigDirectory: String?

    init() throws {
        configDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        originalConfigDirectory = ProcessInfo.processInfo.environment["XDG_CONFIG_HOME"]
        setenv("XDG_CONFIG_HOME", configDirectory.path, 1)

        try FileManager.default.createDirectory(at: hotkeysURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    }

    deinit {
        if let originalConfigDirectory {
            setenv("XDG_CONFIG_HOME", originalConfigDirectory, 1)
        } else {
            unsetenv("XDG_CONFIG_HOME")
        }

        try! FileManager.default.removeItem(at: configDirectory)
    }

    @Test @MainActor
    func testInPlaceEditsAreReloaded() async throws {
        let original = [buildBinding(target: "original")]
        try writeBindings(original)
        let store = HotkeyBindingsStore()
        #expect(store.bindings == original)

        let edited = [buildBinding(target: "edited")]
        try writeInPlace(JSONEncoder().encode(edited))
        try await waitForOutsideEvent { store.bindings == edited }
        #expect(store.loadError == nil)
    }

    @Test @MainActor
    func testAtomicReplacementReattachesTheFileWatcher() async throws {
        try writeBindings([buildBinding(target: "original")])
        let store = HotkeyBindingsStore()

        let replaced = [buildBinding(target: "replaced")]
        try writeBindings(replaced, options: .atomic)
        try await waitForOutsideEvent { store.bindings == replaced }

        let edited = [buildBinding(target: "edited after replacement")]
        try writeInPlace(JSONEncoder().encode(edited))
        try await waitForOutsideEvent { store.bindings == edited }
    }

    @Test @MainActor
    func testInitiallyAbsentFileIsLoadedAndWatchedWhenCreated() async throws {
        let store = HotkeyBindingsStore()
        #expect(store.bindings.isEmpty)
        #expect(store.loadError == nil)

        let created = [buildBinding(target: "created")]
        try writeBindings(created)
        try await waitForOutsideEvent { store.bindings == created }

        let edited = [buildBinding(target: "edited after creation")]
        try writeInPlace(JSONEncoder().encode(edited))
        try await waitForOutsideEvent { store.bindings == edited }
    }

    @Test @MainActor
    func testInvalidInPlaceEditKeepsBindingsUntilValidEdit() async throws {
        let original = [buildBinding(target: "original")]
        try writeBindings(original)
        let store = HotkeyBindingsStore()

        try writeInPlace(Data("[".utf8))
        try await waitForOutsideEvent { store.loadError != nil }
        #expect(store.bindings == original)

        let edited = [buildBinding(target: "recovered")]
        try writeInPlace(JSONEncoder().encode(edited))
        try await waitForOutsideEvent { store.bindings == edited }
        #expect(store.loadError == nil)
    }

    @Test @MainActor
    func testInitiallyInvalidFileRecoversAfterInPlaceEdit() async throws {
        try Data("[".utf8).write(to: hotkeysURL)
        let store = HotkeyBindingsStore()
        #expect(store.loadError != nil)

        let edited = [buildBinding(target: "recovered")]
        try writeInPlace(JSONEncoder().encode(edited))
        try await waitForOutsideEvent { store.bindings == edited }
        #expect(store.loadError == nil)
    }

    @Test @MainActor
    func testSettingsEditPreservesReloadedExternalBindings() async throws {
        let original = buildBinding(target: "original")
        try writeBindings([original])
        let store = HotkeyBindingsStore()

        let external = buildBinding(target: "external")
        try writeInPlace(JSONEncoder().encode([original, external]))
        try await waitForOutsideEvent { store.bindings == [original, external] }

        let added = buildBinding(target: "added in settings")
        store.add(added)
        #expect(try readBindings(from: hotkeysURL) == [original, external, added])
    }

    @Test @MainActor
    func testDeletedFileCanBeRecreatedAndEdited() async throws {
        try writeBindings([buildBinding(target: "original")])
        let store = HotkeyBindingsStore()

        try FileManager.default.removeItem(at: hotkeysURL)
        try await waitForOutsideEvent { store.bindings.isEmpty }
        #expect(store.loadError == nil)

        let recreated = [buildBinding(target: "recreated")]
        try writeBindings(recreated)
        try await waitForOutsideEvent { store.bindings == recreated }

        let edited = [buildBinding(target: "edited after recreation")]
        try writeInPlace(JSONEncoder().encode(edited))
        try await waitForOutsideEvent { store.bindings == edited }
    }

    @Test @MainActor
    func testReleasingStoreClosesWatcherDescriptors() async throws {
        try writeBindings([buildBinding(target: "original")])
        var store: HotkeyBindingsStore? = HotkeyBindingsStore()
        weak let releasedStore = store
        let directory = hotkeysURL.deletingLastPathComponent()
        #expect(try getOpenDescriptors(for: directory).count == 1)
        #expect(try getOpenDescriptors(for: hotkeysURL).count == 1)

        store = nil
        #expect(releasedStore == nil)
        try await waitForOutsideEvent { try hasNoWatcherDescriptors() }
    }

    /// git and most editors replace the file rather than write into it; the pane's next change must build on what they wrote.
    @Test(arguments: [true, false]) @MainActor
    func testReplacingTheTargetOfALinkIsReloaded(isRelativeLink: Bool) async throws {
        let target = try buildDotfilesURL("hotkeys.json")
        try writeBindings([buildBinding(target: "original")], to: target)
        try linkHotkeysFile(to: isRelativeLink ? "../dotfiles/hotkeys.json" : target.path)
        let store = HotkeyBindingsStore()

        let pulled = [buildBinding(target: "pulled")]
        try writeBindings(pulled, to: target, options: .atomic)
        try await waitForOutsideEvent { store.bindings == pulled }

        let edited = [buildBinding(target: "edited after the pull")]
        try writeInPlace(JSONEncoder().encode(edited))
        try await waitForOutsideEvent { store.bindings == edited }
    }

    /// git deletes the file before it writes the new one, so for a moment the link leads nowhere.
    @Test @MainActor
    func testTargetOfALinkDeletedAndRecreatedIsReloaded() async throws {
        let target = try buildDotfilesURL("hotkeys.json")
        try writeBindings([buildBinding(target: "original")], to: target)
        try linkHotkeysFile(to: target.path)
        let store = HotkeyBindingsStore()

        try FileManager.default.removeItem(at: target)
        try await waitForOutsideEvent { store.bindings.isEmpty }

        let recreated = [buildBinding(target: "recreated")]
        try writeBindings(recreated, to: target)
        try await waitForOutsideEvent { store.bindings == recreated }
    }

    /// Replaces the target the way git does, delete, create, write, from another thread, while the store reacts to the deletion. The pause
    /// between the steps grows from 0 to 199 microseconds, so the file is created at every point of that reaction; a store that looks for the
    /// file before it watches its folder misses some of them.
    @Test @MainActor
    func testReplacementOfTheTargetIsNoticedWheneverItComes() async throws {
        let target = try buildDotfilesURL("hotkeys.json")
        try writeBindings([buildBinding(target: "original")], to: target)
        try linkHotkeysFile(to: target.path)
        let store = HotkeyBindingsStore()

        for microseconds in 0..<200 {
            let replaced = [buildBinding(target: "replacement \(microseconds)")]
            let content = try JSONEncoder().encode(replaced)
            try await Task.detached { try replaceFile(at: target, with: content, pausing: .microseconds(microseconds)) }.value

            try await waitForOutsideEvent { store.bindings == replaced }
        }
    }

    @Test @MainActor
    func testLinkToAnotherFileIsFollowed() async throws {
        let firstTarget = try buildDotfilesURL("first.json")
        let secondTarget = try buildDotfilesURL("second/hotkeys.json")
        let second = [buildBinding(target: "second")]
        try writeBindings([buildBinding(target: "first")], to: firstTarget)
        try writeBindings(second, to: secondTarget)
        try linkHotkeysFile(to: firstTarget.path)
        let store = HotkeyBindingsStore()

        try FileManager.default.removeItem(at: hotkeysURL)
        try linkHotkeysFile(to: secondTarget.path)
        try await waitForOutsideEvent { store.bindings == second }

        let replaced = [buildBinding(target: "second replaced")]
        try writeBindings(replaced, to: secondTarget, options: .atomic)
        try await waitForOutsideEvent { store.bindings == replaced }
    }

    @Test @MainActor
    func testReplacingTheFileBehindALinkToALinkIsReloaded() async throws {
        let target = try buildDotfilesURL("work/hotkeys.json")
        let middleLink = try buildDotfilesURL("hotkeys.json")
        try writeBindings([buildBinding(target: "original")], to: target)
        try FileManager.default.createSymbolicLink(atPath: middleLink.path, withDestinationPath: "work/hotkeys.json")
        try linkHotkeysFile(to: middleLink.path)
        let store = HotkeyBindingsStore()

        let replaced = [buildBinding(target: "replaced")]
        try writeBindings(replaced, to: target, options: .atomic)
        try await waitForOutsideEvent { store.bindings == replaced }
    }

    @Test @MainActor
    func testSettingsEditKeepsTheLinkAndWritesItsTarget() throws {
        let target = try buildDotfilesURL("hotkeys.json")
        let original = buildBinding(target: "original")
        try writeBindings([original], to: target)
        try linkHotkeysFile(to: target.path)
        let store = HotkeyBindingsStore()

        let added = buildBinding(target: "added")
        store.add(added)

        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: hotkeysURL.path) == target.path, "The link was replaced by a file")
        #expect(try readBindings(from: target) == [original, added])
    }

    /// The main thread is held between the two changes, so no watcher reports the first one.
    @Test @MainActor
    func testSettingsEditBuildsOnAnExternalChangeNotNoticedYet() throws {
        let original = buildBinding(target: "original")
        try writeBindings([original])
        let store = HotkeyBindingsStore()

        let external = buildBinding(target: "external")
        try writeBindings([original, external], options: .atomic)
        let added = buildBinding(target: "added")
        store.add(added)

        #expect(try readBindings(from: hotkeysURL) == [original, external, added])
        #expect(store.bindings == [original, external, added])
    }

    @Test @MainActor
    func testSettingsEditLeavesAFileThatStoppedParsingAlone() throws {
        try writeBindings([buildBinding(target: "original")])
        let store = HotkeyBindingsStore()

        try Data("[".utf8).write(to: hotkeysURL)
        store.add(buildBinding(target: "added"))

        #expect(try Data(contentsOf: hotkeysURL) == Data("[".utf8))
        #expect(store.loadError != nil)
    }

    /// As when a shortcut is recorded on a row and the row above it was removed meanwhile.
    @Test @MainActor
    func testUpdateReachesItsBindingAfterAnotherIsRemoved() throws {
        try writeBindings(["first", "second", "third"].map(buildBinding))
        let store = HotkeyBindingsStore()
        var second = store.bindings[1]

        store.remove(store.bindings[0])
        second.key = KeyCombo(keyCode: 17, modifiers: [.command])
        store.update(second)

        #expect(store.bindings.map(\.action.target) == ["second", "third"])
        #expect(store.bindings.map(\.key) == [second.key, nil])
        #expect(try readBindings(from: hotkeysURL) == store.bindings)
    }

    @Test @MainActor
    func testUpdateOfARemovedBindingChangesNothing() throws {
        let kept = buildBinding(target: "kept")
        try writeBindings([buildBinding(target: "removed"), kept])
        let store = HotkeyBindingsStore()
        var removed = store.bindings[0]

        store.remove(removed)
        removed.key = KeyCombo(keyCode: 17, modifiers: [.command])
        store.update(removed)

        #expect(store.bindings == [kept])
        #expect(try readBindings(from: hotkeysURL) == [kept])
    }

    /// The second change first reloads the file the first one wrote.
    @Test @MainActor
    func testBindingsKeepTheirIdentityWhenTheirOwnChangeIsReloaded() throws {
        try writeBindings(["first", "second"].map(buildBinding))
        let store = HotkeyBindingsStore()
        let identities = store.bindings.map(\.id)

        var changed = store.bindings[1]
        changed.action.target = "changed"
        store.update(changed)
        changed.action.target = "changed again"
        store.update(changed)

        #expect(store.bindings.map(\.id) == identities)
        #expect(store.bindings[1] == changed)
    }

    @Test @MainActor
    func testOnlyTheKeyAndTheActionAreWritten() throws {
        let store = HotkeyBindingsStore()

        store.add(HotkeyBinding(key: KeyCombo(keyCode: 17, modifiers: [.command]), action: HotkeyAction(type: .toggleKeepAwake, target: "")))

        let entries = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: hotkeysURL)) as? [[String: Any]])
        #expect(entries.map { Set($0.keys) } == [["key", "action"]])
    }

    @Test(arguments: [70000, -1]) @MainActor
    func testKeyCodeOutOfRangeIsAParseError(keyCode: Int) throws {
        let file = #"[{ "key": { "keyCode": \#(keyCode), "modifiers": ["command"] }, "action": { "type": "toggleKeepAwake", "target": "" } }]"#
        try Data(file.utf8).write(to: hotkeysURL)

        let store = HotkeyBindingsStore()

        #expect(store.loadError != nil)
        #expect(store.bindings.isEmpty)
    }

    private var hotkeysURL: URL {
        return configDirectory.appendingPathComponent("mac-utilities/hotkeys.json")
    }

    private func buildBinding(target: String) -> HotkeyBinding {
        return HotkeyBinding(key: nil, action: HotkeyAction(type: .runCommand, target: target))
    }

    private func writeBindings(_ bindings: [HotkeyBinding], options: Data.WritingOptions = []) throws {
        try writeBindings(bindings, to: hotkeysURL, options: options)
    }

    private func writeBindings(_ bindings: [HotkeyBinding], to url: URL, options: Data.WritingOptions = []) throws {
        try JSONEncoder().encode(bindings).write(to: url, options: options)
    }

    private func readBindings(from url: URL) throws -> [HotkeyBinding] {
        return try JSONDecoder().decode([HotkeyBinding].self, from: Data(contentsOf: url))
    }

    /// A path in a dotfiles folder beside the app's own, its folder created.
    private func buildDotfilesURL(_ relativePath: String) throws -> URL {
        let url = configDirectory.appendingPathComponent("dotfiles/" + relativePath)

        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)

        return url
    }

    private func linkHotkeysFile(to destination: String) throws {
        try FileManager.default.createSymbolicLink(atPath: hotkeysURL.path, withDestinationPath: destination)
    }

    private func writeInPlace(_ data: Data) throws {
        let file = try FileHandle(forWritingTo: hotkeysURL)
        defer { try! file.close() }

        try file.truncate(atOffset: 0)
        try file.write(contentsOf: data)
    }

    private func getOpenDescriptors(for url: URL) throws -> Set<Int32> {
        var fileInfo = stat()
        #expect(stat(url.path, &fileInfo) == 0)

        var descriptors = Set<Int32>()
        for name in try FileManager.default.contentsOfDirectory(atPath: "/dev/fd") {
            guard let descriptor = Int32(name) else { continue }
            var descriptorInfo = stat()
            if fstat(descriptor, &descriptorInfo) != 0 { continue }
            if descriptorInfo.st_dev != fileInfo.st_dev { continue }
            if descriptorInfo.st_ino != fileInfo.st_ino { continue }
            descriptors.insert(descriptor)
        }
        return descriptors
    }

    private func hasNoWatcherDescriptors() throws -> Bool {
        if try !getOpenDescriptors(for: hotkeysURL.deletingLastPathComponent()).isEmpty { return false }
        if try !getOpenDescriptors(for: hotkeysURL).isEmpty { return false }
        return true
    }
}

/// Deletes the file, creates it empty and writes the content, pausing between the steps. It spins, since a sleep this short is not precise.
private func replaceFile(at url: URL, with content: Data, pausing pause: Duration) throws {
    try FileManager.default.removeItem(at: url)
    spin(for: pause)

    let descriptor = open(url.path, O_CREAT | O_WRONLY, 0o644)
    let file = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
    spin(for: pause)

    try file.write(contentsOf: content)
}

private func spin(for duration: Duration) {
    let end = ContinuousClock.now.advanced(by: duration)
    while ContinuousClock.now < end {}
}
