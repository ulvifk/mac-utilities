import Combine

/// The installed apps as last scanned: when the settings pane is built, for the names and icons on its rows, and again each time an app
/// picker opens, so an app installed meanwhile is listed. The scan of the application folders takes about 20 ms.
final class InstalledApps: ObservableObject {
    @Published private(set) var apps = getInstalledApps() // by name

    func rescan() {
        apps = getInstalledApps()
    }
}
