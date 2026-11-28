import Foundation
import Testing
@testable import ClockWorkCore

private final class StubCouplingService: ClockWorkServiceProtocol, @unchecked Sendable {
    var stateToReturn: SystemTimeState
    var errorToThrow: Error?
    var readStateCount = 0

    init(autoTimeEnabled: Bool = true, autoTimeZoneEnabled: Bool = false) {
        self.stateToReturn = SystemTimeState(
            autoTimeEnabled: autoTimeEnabled,
            ntpServer: "time.apple.com",
            currentDate: Date(timeIntervalSince1970: 1_700_000_000),
            is24HourTime: true,
            autoTimeZoneEnabled: autoTimeZoneEnabled,
            timeZoneIdentifier: "America/New_York",
            timeZoneDisplayName: "Eastern Standard Time",
            timeZoneCityName: "New York",
            regionIdentifier: "en_US",
            regionDisplayName: "English (United States)"
        )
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
        stateToReturn.autoTimeEnabled = false
        stateToReturn.currentDate = date
    }

    func setAutoTimeZone(_ enabled: Bool) throws {
        if let errorToThrow { throw errorToThrow }
        stateToReturn.autoTimeZoneEnabled = enabled
    }

    func setTimeZone(_ identifier: String) throws {
        if let errorToThrow { throw errorToThrow }
        stateToReturn.autoTimeZoneEnabled = false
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

@Suite("Popover Coupling & Draft Preservation Tests")
struct PopoverCouplingAndDraftsTests {
    @Test("refresh preserves manualDate draft when automatic time is off")
    @MainActor
    func refreshPreservesManualDateDraftWhenAutoTimeOff() {
        let service = StubCouplingService(autoTimeEnabled: false)
        let viewModel = ClockWorkViewModel(
            service: service,
            startTimer: false,
            observeNotifications: false
        )
        let draftDate = Date(timeIntervalSince1970: 1_800_000_000)
        viewModel.manualDate = draftDate

        viewModel.refresh()

        #expect(viewModel.manualDate == draftDate)
    }

    @Test("refresh overwrites manualDate with current time when automatic time is on")
    @MainActor
    func refreshSyncsManualDateWhenAutoTimeOn() {
        let service = StubCouplingService(autoTimeEnabled: true)
        let viewModel = ClockWorkViewModel(
            service: service,
            startTimer: false,
            observeNotifications: false
        )
        let staleDraft = Date(timeIntervalSince1970: 1_500_000_000)
        viewModel.manualDate = staleDraft

        viewModel.refresh()

        #expect(viewModel.manualDate == viewModel.now)
        #expect(viewModel.manualDate != staleDraft)
    }

    @Test("refresh overwrites manualDate with current time on true-to-false autoTimeEnabled transition")
    @MainActor
    func refreshSyncsManualDateOnTrueToFalseTransition() {
        let service = StubCouplingService(autoTimeEnabled: true)
        let viewModel = ClockWorkViewModel(
            service: service,
            startTimer: false,
            observeNotifications: false
        )
        let staleDraft = Date(timeIntervalSince1970: 1_500_000_000)
        viewModel.manualDate = staleDraft

        service.stateToReturn.autoTimeEnabled = false
        viewModel.refresh()

        #expect(viewModel.state.autoTimeEnabled == false)
        #expect(viewModel.manualDate == viewModel.now)
        #expect(viewModel.manualDate != staleDraft)
    }

    @Test("setManualDate syncs manualDate to current time on success and preserves draft on cancellation")
    @MainActor
    func setManualDateSyncsOnSuccessAndPreservesOnCancellation() async {
        let service = StubCouplingService(autoTimeEnabled: false)
        let viewModel = ClockWorkViewModel(
            service: service,
            startTimer: false,
            observeNotifications: false,
            postWriteRefreshDelay: .seconds(10)
        )
        let draftDate = Date(timeIntervalSince1970: 1_800_000_000)
        viewModel.manualDate = draftDate

        // Cancelled write must preserve the user's draft
        service.errorToThrow = ClockWorkError.authorizationCancelled
        let readsBeforeCancel = service.readStateCount
        viewModel.setManualDate(draftDate)
        await waitUntil { !viewModel.isApplying && service.readStateCount > readsBeforeCancel }

        #expect(viewModel.manualDate == draftDate)
        #expect(viewModel.errorMessage == nil)

        // Successful write syncs manualDate to current time
        service.errorToThrow = nil
        let readsBeforeSuccess = service.readStateCount
        viewModel.setManualDate(draftDate)
        await waitUntil { !viewModel.isApplying && service.readStateCount > readsBeforeSuccess }

        #expect(viewModel.manualDate == viewModel.now)
        #expect(viewModel.manualDate != draftDate)
    }

    @Test("Disabling automatic time automatically closes the NTP editor")
    @MainActor
    func disablingAutoTimeAutoClosesNTPEditor() async {
        let service = StubCouplingService(autoTimeEnabled: true)
        let viewModel = ClockWorkViewModel(
            service: service,
            startTimer: false,
            observeNotifications: false,
            postWriteRefreshDelay: .seconds(10)
        )
        viewModel.isEditingNTP = true

        // Cancelled disable keeps NTP editor open
        service.errorToThrow = ClockWorkError.authorizationCancelled
        let readsBeforeCancel = service.readStateCount
        viewModel.setAutoTime(false)
        await waitUntil { !viewModel.isApplying && service.readStateCount > readsBeforeCancel }

        #expect(viewModel.state.autoTimeEnabled == true)
        #expect(viewModel.isEditingNTP == true)

        // Successful disable auto-closes NTP editor
        service.errorToThrow = nil
        let readsBeforeSuccess = service.readStateCount
        viewModel.setAutoTime(false)
        await waitUntil { !viewModel.isApplying && service.readStateCount > readsBeforeSuccess }

        #expect(viewModel.state.autoTimeEnabled == false)
        #expect(viewModel.isEditingNTP == false)
    }
}
