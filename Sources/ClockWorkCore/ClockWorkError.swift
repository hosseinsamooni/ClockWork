import Foundation

/// Errors thrown by `ClockWorkService` and CLI operations.
public enum ClockWorkError: Error, LocalizedError, Equatable, Sendable {
    case invalidArgument(String)
    case commandFailed(status: Int32, message: String)
    case authorizationCancelled

    public var errorDescription: String? {
        switch self {
        case .invalidArgument(let message):
            return message
        case .commandFailed(let status, let message):
            let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Command failed with exit code \(status)." : trimmed
        case .authorizationCancelled:
            return "Administrator authorization was cancelled."
        }
    }
}
