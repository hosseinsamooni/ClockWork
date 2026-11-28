import Foundation
import Testing
@testable import ClockWorkCore

private final class RecordingShellRunner: ShellRunning, @unchecked Sendable {
    var privilegedCalls: [String] = []
    var privilegedError: Error?

    func run(_ executablePath: String, arguments: [String]) throws -> String {
        ""
    }

    func runPrivileged(_ shellCommand: String) throws -> String {
        privilegedCalls.append(shellCommand)
        if let privilegedError { throw privilegedError }
        return ""
    }
}

private func makeIsolatedEnvironment(
    shell: any ShellRunning = RecordingShellRunner(),
    timedPlistPath: String? = nil,
    localtimePath: String? = nil
) -> (env: ClockWorkEnvironment, suiteName: String) {
    let suiteName = "com.clockwork.test.\(UUID().uuidString)"
    let missingPath = FileManager.default.temporaryDirectory
        .appendingPathComponent("missing-\(UUID().uuidString).plist")
        .path
    let env = ClockWorkEnvironment(
        shell: shell,
        sharedDefaultsSuiteName: suiteName,
        localtimePath: localtimePath ?? missingPath,
        autoTimeZonePlistPath: missingPath,
        timedPlistPath: timedPlistPath ?? missingPath,
        ntpConfPath: missingPath
    )
    return (env, suiteName)
}

@Suite("Auto Time Fallback & Atomic Overrides Tests")
struct AutoTimeFallbackAndAtomicOverridesTests {
    @Test("readState defaults autoTimeEnabled to true when timed.plist is unreadable and never recorded")
    func autoTimeDefaultsToTrueWhenUnrecorded() {
        let (env, suiteName) = makeIsolatedEnvironment()
        defer { UserDefaults().removePersistentDomain(forName: suiteName) }

        let service = ClockWorkService(environment: env)
        #expect(service.readState().autoTimeEnabled == true)
    }

    @Test("setAutoTime persists autoTimeEnabled in shared UserDefaults for fallback reads")
    func setAutoTimePersistsFallback() throws {
        let shell = RecordingShellRunner()
        let (env, suiteName) = makeIsolatedEnvironment(shell: shell)
        defer { UserDefaults().removePersistentDomain(forName: suiteName) }

        let service = ClockWorkService(environment: env)

        try service.setAutoTime(false)
        #expect(shell.privilegedCalls == ["systemsetup -setusingnetworktime off"])
        #expect(service.readState().autoTimeEnabled == false)

        try service.setAutoTime(true)
        #expect(shell.privilegedCalls.last == "systemsetup -setusingnetworktime on")
        #expect(service.readState().autoTimeEnabled == true)
    }

    @Test("setAutoTime does not persist fallback when privileged command fails or is cancelled")
    func setAutoTimeDoesNotPersistOnFailure() {
        let shell = RecordingShellRunner()
        shell.privilegedError = ClockWorkError.authorizationCancelled
        let (env, suiteName) = makeIsolatedEnvironment(shell: shell)
        defer { UserDefaults().removePersistentDomain(forName: suiteName) }

        let service = ClockWorkService(environment: env)
        #expect(throws: ClockWorkError.self) {
            try service.setAutoTime(false)
        }
        #expect(service.readState().autoTimeEnabled == true)
    }

    @Test("readState prefers readable timed.plist over persisted shared fallback")
    func readableTimedPlistOverridesFallback() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("clockwork-plist-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let timedURL = tempDir.appendingPathComponent("com.apple.timed.plist")
        let plist: NSDictionary = ["TMAutomaticTimeOnlyEnabled": true]
        plist.write(to: timedURL, atomically: true)

        let shell = RecordingShellRunner()
        let (env, suiteName) = makeIsolatedEnvironment(shell: shell, timedPlistPath: timedURL.path)
        defer { UserDefaults().removePersistentDomain(forName: suiteName) }

        let service = ClockWorkService(environment: env)
        try service.setAutoTime(false)
        #expect(service.readState().autoTimeEnabled == true)
    }

    @Test("setManualDate disables network time and sets date/time in a single privileged call and persists false")
    func setManualDateIsAtomicAndPersistsFalse() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("clockwork-date-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let localtimeURL = tempDir.appendingPathComponent("localtime")
        try FileManager.default.createSymbolicLink(
            atPath: localtimeURL.path,
            withDestinationPath: "/var/db/timezone/zoneinfo/UTC"
        )

        let shell = RecordingShellRunner()
        let (env, suiteName) = makeIsolatedEnvironment(shell: shell, localtimePath: localtimeURL.path)
        defer { UserDefaults().removePersistentDomain(forName: suiteName) }

        let service = ClockWorkService(environment: env)
        // 2026-03-15 14:05:09 UTC
        var components = DateComponents()
        components.year = 2026
        components.month = 3
        components.day = 15
        components.hour = 14
        components.minute = 5
        components.second = 9
        components.timeZone = TimeZone(identifier: "UTC")
        let targetDate = Calendar(identifier: .gregorian).date(from: components)!

        try service.setManualDate(targetDate)

        #expect(shell.privilegedCalls == [
            "systemsetup -setusingnetworktime off && systemsetup -setdate 03:15:26 -settime 14:05:09"
        ])
        #expect(service.readState().autoTimeEnabled == false)
    }

    @Test("setTimeZone disables automatic time zone, signals timed, and sets time zone in a single privileged call")
    func setTimeZoneIsAtomic() throws {
        let shell = RecordingShellRunner()
        let (env, suiteName) = makeIsolatedEnvironment(shell: shell)
        defer { UserDefaults().removePersistentDomain(forName: suiteName) }

        let service = ClockWorkService(environment: env)
        try service.setTimeZone("America/New_York")

        #expect(shell.privilegedCalls == [
            "defaults write /Library/Preferences/com.apple.timezone.auto Active -bool NO && (killall -HUP timed 2>/dev/null || true) && systemsetup -settimezone 'America/New_York'"
        ])
    }
}
