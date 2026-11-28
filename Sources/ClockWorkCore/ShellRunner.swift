import Foundation

/// Abstraction for executing unprivileged and privileged shell commands.
public protocol ShellRunning: Sendable {
    @discardableResult
    func run(_ executablePath: String, arguments: [String]) throws -> String

    @discardableResult
    func runPrivileged(_ shellCommand: String) throws -> String
}

/// Default `ShellRunning` implementation backed by `Process` and `osascript`.
public struct SystemShellRunner: ShellRunning, Sendable {
    public init() {}

    @discardableResult
    public func run(_ executablePath: String, arguments: [String]) throws -> String {
        try ShellRunner.run(executablePath, arguments: arguments)
    }

    @discardableResult
    public func runPrivileged(_ shellCommand: String) throws -> String {
        try ShellRunner.runPrivileged(shellCommand)
    }
}

/// Safe shell and AppleScript escaping and process execution helpers.
public enum ShellRunner {
    /// Wraps a value in single quotes for safe interpolation into `sh -c`.
    public static func shellEscape(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: "'", with: "'\\''")
        return "'\(escaped)'"
    }

    /// Escapes a string for embedding inside an AppleScript double-quoted string literal.
    public static func appleScriptStringEscape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }

    /// Executes an executable with arguments without administrator privileges.
    @discardableResult
    public static func run(_ executablePath: String, arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = arguments

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        try process.run()
        process.waitUntilExit()

        let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
        let stdout = String(data: stdoutData, encoding: .utf8) ?? ""
        let stderr = String(data: stderrData, encoding: .utf8) ?? ""

        if process.terminationStatus != 0 {
            let message = stderr.isEmpty ? stdout : stderr
            throw ClockWorkError.commandFailed(status: process.terminationStatus, message: message)
        }
        return stdout
    }

    /// Executes a shell command via `osascript` with `with administrator privileges` (Touch ID / password prompt).
    @discardableResult
    public static func runPrivileged(_ shellCommand: String) throws -> String {
        let escapedCommand = appleScriptStringEscape(shellCommand)
        let script = "do shell script \"\(escapedCommand)\" with administrator privileges"
        do {
            return try run("/usr/bin/osascript", arguments: ["-e", script])
        } catch let error as ClockWorkError {
            if case .commandFailed(_, let message) = error {
                let lower = message.lowercased()
                if lower.contains("user canceled") || lower.contains("user cancelled") || lower.contains("-128") {
                    throw ClockWorkError.authorizationCancelled
                }
            }
            throw error
        }
    }
}
