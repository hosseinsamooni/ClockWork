import Foundation
import Testing
@testable import ClockWorkCore

private final class StubClockWorkService: ClockWorkServiceProtocol, @unchecked Sendable {
    var stateToReturn: SystemTimeState
    var errorToThrow: Error?
    var readStateCount = 0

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
        readStateCount += 1
        return stateToReturn
    }

    func set24HourTime(_ enabled: Bool) throws {
        if let errorToThrow { throw errorToThrow }
        stateToReturn.is24HourTime = enabled
    }

    func setRegion(_ localeIdentifier: String) throws {
        if let errorToThrow { throw errorToThrow }
        stateToReturn.regionIdentifier = localeIdentifier
    }

    func setAutoTime(_ enabled: Bool) throws {
        if let errorToThrow { throw errorToThrow }
        stateToReturn.autoTimeEnabled = enabled
    }

    func setNTPServer(_ server: String) throws {
        if let errorToThrow { throw errorToThrow }
        stateToReturn.ntpServer = server
    }

    func setManualDate(_ date: Date) throws {
        if let errorToThrow { throw errorToThrow }
        stateToReturn.currentDate = date
    }

    func setAutoTimeZone(_ enabled: Bool) throws {
        if let errorToThrow { throw errorToThrow }
        stateToReturn.autoTimeZoneEnabled = enabled
    }

    func setTimeZone(_ identifier: String) throws {
        if let errorToThrow { throw errorToThrow }
        stateToReturn.timeZoneIdentifier = identifier
    }
}

@MainActor
private func waitUntil(
    timeoutSeconds: TimeInterval = 2.0,
    condition: @escaping @MainActor () -> Bool
) async {
    let deadline = Date().addingTimeInterval(timeoutSeconds)
    while !condition() && Date() < deadline {
        try? await Task.sleep(for: .milliseconds(10))
    }
}

@Suite("Quiet Auth Cancellation & Post-Write Refresh Tests")
struct QuietAuthAndPostWriteRefreshTests {
    @Test("Cancelling administrator authorization in view model reverts state quietly without errorMessage")
    @MainActor
    func quietCancellationInViewModel() async {
        let service = StubClockWorkService()
        let viewModel = ClockWorkViewModel(
            service: service,
            startTimer: false,
            observeNotifications: false
        )
        let initialReads = service.readStateCount

        service.errorToThrow = ClockWorkError.authorizationCancelled
        viewModel.setAutoTime(false)

        await waitUntil { !viewModel.isApplying && service.readStateCount > initialReads }

        #expect(viewModel.isApplying == false)
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.state.autoTimeEnabled == true)
        #expect(service.readStateCount > initialReads)
    }

    @Test("Real errors still populate errorMessage in view model")
    @MainActor
    func realErrorsPopulateErrorMessage() async {
        let service = StubClockWorkService()
        let viewModel = ClockWorkViewModel(
            service: service,
            startTimer: false,
            observeNotifications: false
        )
        let initialReads = service.readStateCount

        service.errorToThrow = ClockWorkError.commandFailed(status: 1, message: "systemsetup failed")
        viewModel.setNTPServer("bad.server")

        await waitUntil { !viewModel.isApplying && service.readStateCount > initialReads }

        #expect(viewModel.isApplying == false)
        #expect(viewModel.errorMessage == "systemsetup failed")
        #expect(service.readStateCount > initialReads)
    }

    @Test("Privileged writes trigger immediate refresh plus single delayed follow-up refresh")
    @MainActor
    func privilegedWriteTriggersDelayedFollowUpRefresh() async {
        let service = StubClockWorkService()
        let viewModel = ClockWorkViewModel(
            service: service,
            startTimer: false,
            observeNotifications: false,
            postWriteRefreshDelay: .milliseconds(50)
        )
        let initialReads = service.readStateCount

        viewModel.setAutoTime(false)

        // Wait for immediate refresh
        await waitUntil { !viewModel.isApplying && service.readStateCount >= initialReads + 1 }
        #expect(service.readStateCount == initialReads + 1)

        // Wait for single delayed follow-up refresh
        await waitUntil { service.readStateCount >= initialReads + 2 }
        #expect(service.readStateCount == initialReads + 2)

        // Ensure no extra follow-up refreshes fire after the single delayed one
        try? await Task.sleep(for: .milliseconds(100))
        #expect(service.readStateCount == initialReads + 2)
    }

    @Test("Unprivileged writes trigger only immediate refresh without delayed follow-up")
    @MainActor
    func unprivilegedWriteDoesNotTriggerDelayedRefresh() async {
        let service = StubClockWorkService()
        let viewModel = ClockWorkViewModel(
            service: service,
            startTimer: false,
            observeNotifications: false,
            postWriteRefreshDelay: .milliseconds(50)
        )
        let initialReads = service.readStateCount

        viewModel.set24HourTime(false)

        await waitUntil { !viewModel.isApplying && service.readStateCount >= initialReads + 1 }
        try? await Task.sleep(for: .milliseconds(100))
        #expect(service.readStateCount == initialReads + 1)
    }

    @Test("Changing System Region refreshes timeZoneCities and regions option lists")
    @MainActor
    func changingRegionRefreshesPickerLists() async {
        let service = StubClockWorkService()
        let viewModel = ClockWorkViewModel(
            service: service,
            startTimer: false,
            observeNotifications: false
        )
        let initialUSRegion = viewModel.regions.first { $0.regionCode == "US" }?.countryName
        let initialNYZoneName = viewModel.timeZoneCities.first { $0.id == "America/New_York" }?.timeZoneName

        viewModel.setRegion("fr_FR")

        await waitUntil { !viewModel.isApplying && viewModel.state.regionIdentifier == "fr_FR" }

        let updatedUSRegion = viewModel.regions.first { $0.regionCode == "US" }?.countryName
        let updatedNYZoneName = viewModel.timeZoneCities.first { $0.id == "America/New_York" }?.timeZoneName

        #expect(initialUSRegion == "United States")
        #expect(updatedUSRegion == "États-Unis")
        #expect(updatedNYZoneName != nil)
        #expect(updatedNYZoneName != initialNYZoneName)
    }

    @Test("CLI throws authorizationCancelled with expected message when authorization is cancelled")
    func cliCancellationError() {
        let service = StubClockWorkService()
        service.errorToThrow = ClockWorkError.authorizationCancelled

        do {
            _ = try ClockWorkCLI.run(arguments: ["auto-time", "off"], service: service)
            Issue.record("Expected ClockWorkError.authorizationCancelled to be thrown")
        } catch let error as ClockWorkError {
            #expect(error == .authorizationCancelled)
            #expect(error.errorDescription == "Administrator authorization was cancelled.")
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }
}
