/// Where Quit starts. dispatch and task quit as the app's Quit buttons do, from a main-queue job and from a Task; native is AppKit's own
/// request, made outside any main-queue job, as a Quit from the Dock or a logout is. terminationSignal is the SIGTERM install.sh and
/// uninstall.sh send, on its own or while the features clean up for a quit already under way.
enum TerminationContext: String, CaseIterable, Codable, Sendable {
    case dispatch
    case task
    case native
    case terminationSignal
    case terminationSignalWhileQuitting
}
