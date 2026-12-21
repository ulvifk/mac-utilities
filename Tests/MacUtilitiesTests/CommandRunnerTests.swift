import Foundation
import Testing
@testable import MacUtilities

/// Runs real commands through the login shell. ZDOTDIR points the shell at startup files of the test's own, so the developer's never run.
@Suite(.serialized)
@MainActor final class CommandRunnerTests {
    private let folder: URL
    private let originalStartupFolder: String?
    private let runner = CommandRunner()

    init() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        originalStartupFolder = ProcessInfo.processInfo.environment["ZDOTDIR"]
        setenv("ZDOTDIR", folder.path, 1)

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit {
        if let originalStartupFolder {
            setenv("ZDOTDIR", originalStartupFolder, 1)
        } else {
            unsetenv("ZDOTDIR")
        }

        try! FileManager.default.removeItem(at: folder)
    }

    @Test(arguments: [
        ("echo first >&2; echo 'no such song' >&2; echo >&2; exit 3", "Last run failed with exit status 3: no such song"),
        ("echo 'not an error'; exit 1", "Last run failed with exit status 1"),
        ("no-such-tool", "Last run failed with exit status 127: zsh:1: command not found: no-such-tool"),
        ("kill -TERM $$", "Last run was ended by signal 15"),
    ])
    func failureSaysHowTheCommandEnded(command: String, failure: String) async throws {
        runner.run(command)

        try await waitForOutsideEvent { runner.lastFailures == [command: failure] }
    }

    @Test
    func successClearsTheFailureOfThatCommandOnly() async throws {
        let songFile = folder.appendingPathComponent("song")
        let play = "cat '\(songFile.path)'"
        runner.run(play)
        runner.run("exit 1")
        try await waitForOutsideEvent { runner.lastFailures.count == 2 }

        try Data().write(to: songFile)
        runner.run(play)
        try await waitForOutsideEvent { runner.lastFailures.count == 1 }

        #expect(runner.lastFailures["exit 1"] != nil)
    }

    @Test
    func commandsFindTheToolsOnTheLoginShellsPath() async throws {
        let toolFolder = folder.appendingPathComponent("bin")
        let output = folder.appendingPathComponent("output")
        try FileManager.default.createDirectory(at: toolFolder, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(atPath: toolFolder.path + "/make-file", withDestinationPath: "/usr/bin/touch")
        try Data("export PATH=\"\(toolFolder.path):$PATH\"".utf8).write(to: folder.appendingPathComponent(".zprofile"))

        runner.run("make-file '\(output.path)'")

        try await waitForOutsideEvent { FileManager.default.fileExists(atPath: output.path) }
    }

    /// More error output than a pipe holds, so a runner that does not take it off a pipe leaves the command stuck before its end.
    @Test
    func aCommandWritingManyErrorsRunsOnAndHasNotFailedUntilItEnds() async throws {
        let written = folder.appendingPathComponent("written")
        let hold = folder.appendingPathComponent("hold") // the command runs until it is gone
        try Data().write(to: hold)
        let command = """
            yes 'some error' | head -n 100000 >&2; touch '\(written.path)'
            while [ -e '\(hold.path)' ]; do sleep 0.01; done; echo 'the last error' >&2; exit 1
            """
        runner.run(command)

        try await waitForOutsideEvent { FileManager.default.fileExists(atPath: written.path) }
        await letMainQueueRun()
        #expect(runner.lastFailures.isEmpty)

        try FileManager.default.removeItem(at: hold)
        try await waitForOutsideEvent { runner.lastFailures == [command: "Last run failed with exit status 1: the last error"] }
    }

    /// The app is an exit test here, a child process of the test runner; its command writes an error once that process is gone.
    @Test
    func commandRunsOnAfterTheAppHasQuit() async throws {
        let output = folder.appendingPathComponent("output")
        await #expect(processExitsWith: .success) { [outputPath = output.path as String] in
            CommandRunner().run("""
                while kill -0 \(getpid()); do sleep 0.01; done; echo 'still running' >&2; touch '\(outputPath)'
                """)
            exit(EXIT_SUCCESS)
        }

        try await waitForOutsideEvent { FileManager.default.fileExists(atPath: output.path) }
    }
}
