import AppKit
import os

/// Quits the app, unless it is quitting already: a second terminate makes AppKit end the app at once, cutting off the features' cleanup.
/// Leaves the caller's main-queue job before AppKit enters its deferred-termination run loop.
func terminateApplication() {
    let runLoop = CFRunLoopGetMain()
    CFRunLoopPerformBlock(runLoop, CFRunLoopMode.commonModes.rawValue) {
        let controller = NSApplication.shared.delegate as! AppController
        if controller.isTerminating { return }
        NSApplication.shared.terminate(nil)
    }
    CFRunLoopWakeUp(runLoop)
}

/// Makes SIGTERM, which install.sh and uninstall.sh end the app with, quit like the Quit button for as long as the returned source is kept.
func quitOnTerminationSignal() -> DispatchSourceSignal {
    let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
    source.setEventHandler {
        Logger.core.notice("SIGTERM received")
        terminateApplication()
    }
    source.resume()

    // Replaces the default action, which ends the process. Only once the source listens: a SIGTERM before that must still end the process, or
    // it would be lost and the scripts would wait forever. An empty handler, unlike SIG_IGN, is not inherited by child processes.
    signal(SIGTERM) { _ in }
    return source
}
