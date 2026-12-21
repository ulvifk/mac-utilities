/// Whether the shortcuts work and, when they don't, why; with several reasons at once, the first one listed here.
enum ShortcutsStatus {
    case off // no event tap: Accessibility is not granted
    case paused
    case blocked // an app has Secure Input on
    case active
}
