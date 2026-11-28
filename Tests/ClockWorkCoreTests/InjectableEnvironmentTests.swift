import Foundation
import Testing
@testable import ClockWorkCore

private final class MockShellRunner: ShellRunning, @unchecked Sendable {
    struct RunCall: Equatable {
        let executablePath: String
        let arguments: [String]
    }

    var runCalls: [RunCall] = []
    var privilegedCalls: [String] = []
    var runError: Error?
    var privilegedError: Error?

    func run(_ executablePath: String, arguments: [String]) throws -> String {
        runCalls.append(RunCall(executablePath: executablePath, arguments: arguments))
        if let runError { throw runError }
        return ""
    }

    func runPrivileged(_ shellCommand: String) throws -> String {
        privilegedCalls.append(shellCommand)
        if let privilegedError { throw privilegedError }
        return ""
    }
}

private final class MockClockWorkService: ClockWorkServiceProtocol, @unchecked Sendable {
    var stateToReturn: SystemTimeState
    var recordedActions: [String] = []

    init(state: SystemTimeState = SystemTimeState(
        autoTimeEnabled: true,
        ntpServer: "time.apple.com",
        currentDate: Date(timeIntervalSince1970: 1_700_000_000),
        is24HourTime: true,
        autoTimeZoneEnabled: false,
        timeZoneIdentifier: "America/New_York",
        timeZoneDisplayName: "Eastern Standard Time",
        timeZoneCityName: "New York",
        regionIdentifier: "en_US",
        regionDisplayName: "English (United States)"
    )) {
        self.stateToReturn = state
    }

    func readState() -> SystemTimeState {
        recordedActions.append("readState")
        return stateToReturn
    }

    func set24HourTime(_ enabled: Bool) throws {
        recordedActions.append("set24HourTime(\(enabled))")
        stateToReturn.is24HourTime = enabled
    }

    func setRegion(_ localeIdentifier: String) throws {
        recordedActions.append("setRegion(\(localeIdentifier))")
        stateToReturn.regionIdentifier = localeIdentifier
    }

    func setAutoTime(_ enabled: Bool) throws {
        recordedActions.append("setAutoTime(\(enabled))")
        stateToReturn.autoTimeEnabled = enabled
    }

    func setNTPServer(_ server: String) throws {
        recordedActions.append("setNTPServer(\(server))")
        stateToReturn.ntpServer = server
    }

    func setManualDate(_ date: Date) throws {
        recordedActions.append("setManualDate")
        stateToReturn.currentDate = date
    }

    func setAutoTimeZone(_ enabled: Bool) throws {
        recordedActions.append("setAutoTimeZone(\(enabled))")
        stateToReturn.autoTimeZoneEnabled = enabled
    }

    func setTimeZone(_ identifier: String) throws {
        recordedActions.append("setTimeZone(\(identifier))")
        stateToReturn.timeZoneIdentifier = identifier
    }
}

@Suite("Injectable Environment & ViewModel Tests")
struct InjectableEnvironmentTests {
    @Test("ClockWorkEnvironment.live preserves production defaults")
    func liveEnvironmentDefaults() {
        let env = ClockWorkEnvironment.live
        #expect(env.localtimePath == "/etc/localtime")
        #expect(env.autoTimeZonePlistPath == "/Library/Preferences/com.apple.timezone.auto.plist")
        #expect(env.timedPlistPath == "/private/var/db/timed/com.apple.timed.plist")
        #expect(env.ntpConfPath == "/etc/ntp.conf")
        #expect(env.sharedDefaultsSuiteName == "com.clockwork.shared")
        #expect(env.shell is SystemShellRunner)
    }

    @Test("ClockWorkService uses injected environment paths and shell runner")
    func serviceUsesInjectedEnvironment() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("clockwork-env-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let ntpConfURL = tempDir.appendingPathComponent("ntp.conf")
        try "server time.google.com.\n".write(to: ntpConfURL, atomically: true, encoding: .utf8)

        let autoTZURL = tempDir.appendingPathComponent("com.apple.timezone.auto.plist")
        let autoTZPlist: NSDictionary = ["Active": true]
        autoTZPlist.write(to: autoTZURL, atomically: true)

        let timedURL = tempDir.appendingPathComponent("com.apple.timed.plist")
        let timedPlist: NSDictionary = ["TMAutomaticTimeOnlyEnabled": false]
        timedPlist.write(to: timedURL, atomically: true)

        let localtimeURL = tempDir.appendingPathComponent("localtime")
        try FileManager.default.createSymbolicLink(
            atPath: localtimeURL.path,
            withDestinationPath: "/var/db/timezone/zoneinfo/Europe/London"
        )

        let mockShell = MockShellRunner()
        let suiteName = "com.clockwork.test.\(UUID().uuidString)"
        let env = ClockWorkEnvironment(
            shell: mockShell,
            sharedDefaultsSuiteName: suiteName,
            localtimePath: localtimeURL.path,
            autoTimeZonePlistPath: autoTZURL.path,
            timedPlistPath: timedURL.path,
            ntpConfPath: ntpConfURL.path
        )
        let service = ClockWorkService(environment: env)

        let state = service.readState()
        #expect(state.ntpServer == "time.google.com")
        #expect(state.autoTimeZoneEnabled == true)
        #expect(state.autoTimeEnabled == false)
        #expect(state.timeZoneIdentifier == "Europe/London")

        try service.setNTPServer("time.cloudflare.com")
        #expect(mockShell.privilegedCalls == ["systemsetup -setnetworktimeserver 'time.cloudflare.com'"])
    }

    @Test("ClockWorkCLI accepts ClockWorkServiceProtocol")
    func cliAcceptsProtocolService() throws {
        let mockService = MockClockWorkService()
        let output = try ClockWorkCLI.run(arguments: ["ntp", "pool.ntp.org"], service: mockService)
        #expect(output.contains("pool.ntp.org"))
        #expect(mockService.recordedActions.contains("setNTPServer(pool.ntp.org)"))
    }

    @Test("ClockWorkViewModel lives in ClockWorkCore and accepts ClockWorkServiceProtocol")
    @MainActor
    func viewModelInCoreUsesInjectedService() {
        let mockService = MockClockWorkService()
        let viewModel = ClockWorkViewModel(
            service: mockService,
            startTimer: false,
            observeNotifications: false
        )
        #expect(viewModel.state.timeZoneIdentifier == "America/New_York")
        #expect(viewModel.state.ntpServer == "time.apple.com")
        #expect(mockService.recordedActions == ["readState"])

        mockService.stateToReturn.ntpServer = "time.google.com"
        viewModel.refresh()
        #expect(viewModel.state.ntpServer == "time.google.com")
    }
}
