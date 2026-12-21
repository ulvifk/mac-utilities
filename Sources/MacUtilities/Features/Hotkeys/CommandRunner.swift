import Combine
import Foundation
import os

private let errorOutputTailLength: UInt64 = 4096

/// Runs the hotkeys' shell commands and remembers which of them failed, for their rows in the settings pane.
final class CommandRunner: ObservableObject {
    /// [command] -> how its last finished run failed, none when that run succeeded.
    /// e.g. "brw update" -> "Last run failed with exit status 127: zsh:1: command not found: brw"
    ///
    /// By the command's text, not its binding's id, which is new after every reload of the file; an edited command starts without a failure.
    @Published private(set) var lastFailures: [String: String] = [:]

    /// Through /bin/zsh -lc, so with the PATH the user's login shell sets up; not waited for, and the command outlives the app.
    ///
    /// The error output goes to a file rather than a pipe, which would end a command that still writes to it once the app has quit.
    func run(_ command: String) {
        let errorFile = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        FileManager.default.createFile(atPath: errorFile.path, contents: nil)
        let errorOutput = try! FileHandle(forReadingFrom: errorFile)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", command]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = try! FileHandle(forWritingTo: errorFile)
        process.terminationHandler = { [weak self] process in
            DispatchQueue.main.async { self?.recordOutcome(of: process, running: command, errorOutput: errorOutput) }
        }

        try! process.run()
        try! FileManager.default.removeItem(at: errorFile) // only the name: the open file stays until the app and the command close it
    }

    private func recordOutcome(of process: Process, running command: String, errorOutput: FileHandle) {
        if hasSucceeded(process) {
            lastFailures[command] = nil
            return
        }

        let failure = describeFailure(of: process)
        let lastErrorLine = readLastLine(of: errorOutput)
        Logger.hotkeys.error("Command \(command, privacy: .private): \(failure, privacy: .public): \(lastErrorLine ?? "no error output", privacy: .private)")

        lastFailures[command] = [failure, lastErrorLine].compactMap { $0 }.joined(separator: ": ")
    }
}

private func hasSucceeded(_ process: Process) -> Bool {
    if process.terminationReason != .exit { return false }
    return process.terminationStatus == 0
}

private func describeFailure(of process: Process) -> String {
    switch process.terminationReason {
    case .uncaughtSignal: return "Last run was ended by signal \(process.terminationStatus)"
    default: return "Last run failed with exit status \(process.terminationStatus)"
    }
}

/// The last line with any text, nil when there is none. Reads only the end of the file, as a command can write any amount.
private func readLastLine(of file: FileHandle) -> String? {
    let length = try! file.seekToEnd()
    try! file.seek(toOffset: length - min(length, errorOutputTailLength))
    let tail = String(decoding: file.readData(ofLength: Int(errorOutputTailLength)), as: UTF8.self)

    return tail.trimmingCharacters(in: .whitespacesAndNewlines).split(whereSeparator: \.isNewline).last.map(String.init)
}
