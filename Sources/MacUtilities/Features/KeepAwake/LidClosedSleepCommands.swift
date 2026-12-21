import Foundation

private let pmsetPath = "/usr/bin/pmset"
private let watchdogName = "mac-utilities-lid-closed-sleep-watchdog" // in the watchdog's arguments, where uninstall.sh finds it too

/// sudo -n pmset -a disablesleep 0 or 1, through the sudoers line install.sh installs; not yet launched.
func buildLidClosedSleepCommand(disabled: Bool) -> Process {
    let command = Process()
    command.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
    command.arguments = ["-n", pmsetPath, "-a", "disablesleep", disabled ? "1" : "0"]
    return command
}

/// A shell that waits for the given process to exit, then retries restoring lid-closed sleep every five seconds until pmset succeeds; not yet launched.
func buildLidClosedSleepWatchdog(watching processIdentifier: Int32) -> Process {
    let watchdog = Process()
    watchdog.executableURL = URL(fileURLWithPath: "/bin/sh")
    watchdog.arguments = [
        "-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 5; done; until sudo -n \(pmsetPath) -a disablesleep 0; do sleep 5; done",
        watchdogName, String(processIdentifier),
    ]
    return watchdog
}

/// A pkill that ends the watchdog of the given process, if one runs; not yet launched.
func buildLidClosedSleepWatchdogTermination(watching processIdentifier: Int32) -> Process {
    let termination = Process()
    termination.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
    termination.arguments = ["-f", "\(watchdogName) \(processIdentifier)$"]
    return termination
}

/// Launches the process and returns its exit status, leaving the main thread free while it runs.
@MainActor func runProcess(_ process: Process) async -> Int32 {
    return await withCheckedContinuation { continuation in
        process.terminationHandler = { process in
            continuation.resume(returning: process.terminationStatus)
        }
        try! process.run()
    }
}
