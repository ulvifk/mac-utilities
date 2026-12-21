import Combine
import Foundation
import os

/// Reads, writes, and watches hotkeys.json in the config directory, which may be a link to a file elsewhere, in a dotfiles repository for
/// example.
final class HotkeyBindingsStore: ObservableObject {
    let path: String

    @Published private(set) var bindings: [HotkeyBinding] = []
    /// Why the file does not parse right now; the pane shows it and writes nothing while it is set, so hand edits are never overwritten.
    @Published private(set) var loadError: String?

    private let directory: String
    private var watchers: [DispatchSourceFileSystemObject] = []

    init() {
        directory = getConfigDirectory() + "/mac-utilities"
        path = directory + "/hotkeys.json"

        try! FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)

        watchAndLoad()
    }

    deinit {
        cancelWatchers()
    }

    func add(_ binding: HotkeyBinding) {
        edit { $0 + [binding] }
    }

    /// Puts the binding in the place of the one it is a changed copy of.
    func update(_ binding: HotkeyBinding) {
        edit { bindings in bindings.map { $0.id == binding.id ? binding : $0 } }
    }

    func remove(_ binding: HotkeyBinding) {
        edit { bindings in bindings.filter { $0.id != binding.id } }
    }

    /// Saves an edit from the pane, applied to what the file says now rather than to the bindings in memory, so a change of the file that was
    /// not noticed yet is never overwritten. Reloading such a change replaces every binding, so an edit of one of the old ones does nothing.
    private func edit(_ getEditedBindings: ([HotkeyBinding]) -> [HotkeyBinding]) {
        load()
        if loadError != nil { return }

        let editedBindings = getEditedBindings(bindings)
        if editedBindings == bindings { return }

        save(editedBindings)
    }

    /// Written in place, not atomically: that keeps a link a link and writes the file it leads to.
    private func save(_ updated: [HotkeyBinding]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]

        try! encoder.encode(updated).write(to: URL(fileURLWithPath: path))
        bindings = updated
        Logger.hotkeys.notice("Saved \(updated.count, privacy: .public) hotkey bindings to \(self.path, privacy: .public)")
    }

    /// A file that does not parse, half-typed in an editor for instance, leaves the current bindings in place.
    private func load() {
        loadError = nil
        guard let data = FileManager.default.contents(atPath: path) else {
            Logger.hotkeys.notice("No hotkey bindings: \(self.path, privacy: .public) does not exist")
            bindings = []
            return
        }

        do {
            let loaded = try JSONDecoder().decode([HotkeyBinding].self, from: data)
            if loaded == bindings { return }
            bindings = loaded
            Logger.hotkeys.notice("Loaded \(loaded.count, privacy: .public) hotkey bindings from \(self.path, privacy: .public)")
        } catch {
            loadError = "\(error)"
            Logger.hotkeys.error("\(self.path, privacy: .public) not loaded, keeping the current bindings: \(String(describing: error), privacy: .public)")
        }
    }

    /// Runs at launch and after every change of a watched path, which can have put another file behind the path. Loads only once every path
    /// is watched, so a change that comes too late to be loaded is noticed.
    private func watchAndLoad() {
        cancelWatchers()
        watchers = buildWatchers()

        load()
    }

    private func cancelWatchers() {
        for watcher in watchers {
            watcher.cancel()
        }
    }

    /// Watches every folder where replacing an entry changes what the file says, its own and, while it is a link, those of the files it leads
    /// to, and then the file itself, for edits in place.
    /// e.g. config/hotkeys.json -> dotfiles/hotkeys.json: config, dotfiles, config/hotkeys.json
    ///
    /// The order matters, as git may be replacing the file meanwhile, deleting it before it creates and writes the new one: a folder is watched
    /// before the link in it is read, and all of them before the file is opened. A file missing then, or replaced later, is reported by its
    /// folder.
    private func buildWatchers() -> [DispatchSourceFileSystemObject] {
        var watchers = [buildWatcher(path: directory)]
        var folder = directory
        var file = path

        for _ in 0..<MAXSYMLINKS {
            guard let destination = try? FileManager.default.destinationOfSymbolicLink(atPath: file) else { break }

            file = destination.hasPrefix("/") ? destination : folder + "/" + destination
            folder = (file as NSString).deletingLastPathComponent
            watchers.append(buildWatcher(path: folder))
        }

        watchers.append(buildWatcher(path: path))
        return watchers.compactMap { $0 }
    }

    /// Nil while nothing is at the path.
    private func buildWatcher(path: String) -> DispatchSourceFileSystemObject? {
        let descriptor = open(path, O_EVTONLY)
        if descriptor == -1 { return nil }

        let watcher = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: .write, queue: .main)
        watcher.setEventHandler { [weak self] in self?.watchAndLoad() }
        watcher.setCancelHandler { close(descriptor) }
        watcher.resume()

        return watcher
    }
}

private func getConfigDirectory() -> String {
    return ProcessInfo.processInfo.environment["XDG_CONFIG_HOME"] ?? NSHomeDirectory() + "/.config"
}
