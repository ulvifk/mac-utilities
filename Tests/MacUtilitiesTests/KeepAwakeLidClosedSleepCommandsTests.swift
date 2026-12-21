import Foundation
import Testing
@testable import MacUtilities

/// The processes SystemPowerManagement launches, inspected or run without sudo or pmset.
struct KeepAwakeLidClosedSleepCommandsTests {
    @Test(arguments: [true, false])
    func lidClosedSleepCommandRunsPmsetThroughSudo(disabled: Bool) {
        let command = buildLidClosedSleepCommand(disabled: disabled)

        #expect(command.executableURL?.path == "/usr/bin/sudo", "The command changed its executable")
        #expect(command.arguments == ["-n", "/usr/bin/pmset", "-a", "disablesleep", disabled ? "1" : "0"], "The command changed its arguments")
    }

    /// The process exits with the status written to its standard input, so the test decides when it terminates.
    @Test(arguments: [Int32(0), Int32(1)]) @MainActor
    func runProcessLeavesTheMainLoopResponsiveUntilTheProcessExits(exitStatus: Int32) async throws {
        let process = Process()
        let input = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "read status; exit $status"]
        process.standardInput = input
        defer { try! input.fileHandleForWriting.close() }

        var status: Int32?
        Task { @MainActor in
            let finishedStatus = await runProcess(process)
            dispatchPrecondition(condition: .onQueue(.main)) // the command must return on the main thread
            status = finishedStatus
        }
        try await waitUntil { process.isRunning }

        var mainQueueProgressed = false
        DispatchQueue.main.async { mainQueueProgressed = true }
        try await waitUntil { mainQueueProgressed }
        #expect(status == nil, "The power command finished before its process terminated")

        input.fileHandleForWriting.write("\(exitStatus)\n".data(using: .utf8)!)
        try await waitForOutsideEvent { status != nil }
        #expect(status == exitStatus, "The command ignored its termination status")
    }

    /// Runs the watchdog's own process against an app that has already exited, with a sudo that fails twice before succeeding.
    @Test @MainActor
    func watchdogRetriesAfterTheAppExitsUntilRestoreSucceeds() async throws {
        try await withFakeSudo(succeedingFromAttempt: 3) { environment, attemptsFile in
            let exitedApp = Process()
            exitedApp.executableURL = URL(fileURLWithPath: "/usr/bin/true")
            try exitedApp.run()
            exitedApp.waitUntilExit()

            let watchdog = buildLidClosedSleepWatchdog(watching: exitedApp.processIdentifier)
            watchdog.environment = environment
            try watchdog.run()
            watchdog.waitUntilExit()

            #expect(watchdog.terminationStatus == 0)
            let attempts = try String(contentsOf: attemptsFile, encoding: .utf8).split(separator: "\n")
            #expect(attempts.count == 3)
            #expect(attempts.allSatisfy { $0 == "-n /usr/bin/pmset -a disablesleep 0" })
        }
    }

    /// Ends the watchdog of this process, which waits for it to exit, and not the one of a pid that only starts with the same digits.
    @Test @MainActor
    func watchdogTerminationEndsOnlyTheWatchdogOfTheGivenProcess() async throws {
        try await withFakeSudo(succeedingFromAttempt: .max) { environment, _ in
            let processIdentifier = ProcessInfo.processInfo.processIdentifier
            let watchdog = buildLidClosedSleepWatchdog(watching: processIdentifier)
            let otherWatchdog = buildLidClosedSleepWatchdog(watching: processIdentifier * 10)
            for process in [watchdog, otherWatchdog] {
                process.environment = environment
                try process.run()
            }
            defer { kill(watchdog.processIdentifier, SIGKILL) }

            let status = await runProcess(buildLidClosedSleepWatchdogTermination(watching: processIdentifier))
            kill(otherWatchdog.processIdentifier, SIGKILL) // it dies of the first signal sent to it
            otherWatchdog.waitUntilExit()

            #expect(status == 0, "No watchdog was found")
            #expect(otherWatchdog.terminationStatus == SIGKILL, "Another process's watchdog was ended")
            try await waitForOutsideEvent { !watchdog.isRunning }
        }
    }

    /// Runs the body with an environment for watchdogs whose sudo only records its arguments, a line per attempt, and whose sleep is short.
    /// PATH holds nothing else, so a watchdog that outlives the test cannot reach the real sudo.
    @MainActor
    private func withFakeSudo(succeedingFromAttempt firstSuccess: Int, _ body: @MainActor ([String: String], URL) async throws -> Void) async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try! FileManager.default.removeItem(at: directory) }

        let attemptsFile = directory.appendingPathComponent("restore-attempts")
        try writeExecutable("""
        #!/bin/sh
        printf '%s\\n' "$*" >> "$RESTORE_ATTEMPTS"
        attempts=$(/usr/bin/wc -l < "$RESTORE_ATTEMPTS")
        test "$attempts" -ge \(firstSuccess)
        """, to: directory.appendingPathComponent("sudo"))
        try writeExecutable("#!/bin/sh\nexec /bin/sleep 0.02\n", to: directory.appendingPathComponent("sleep"))

        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = directory.path
        environment["RESTORE_ATTEMPTS"] = attemptsFile.path
        try await body(environment, attemptsFile)
    }

    private func writeExecutable(_ script: String, to file: URL) throws {
        try script.write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
    }
}
