import Foundation
import Testing
@testable import ClockWorkCore

private final class StubFormattingService: ClockWorkServiceProtocol, @unchecked Sendable {
    var stateToReturn: SystemTimeState

    init(
        currentDate: Date,
        is24HourTime: Bool,
        timeZoneIdentifier: String = "UTC",
        regionIdentifier: String
    ) {
        self.stateToReturn = SystemTimeState(
            autoTimeEnabled: true,
            ntpServer: "time.apple.com",
            currentDate: currentDate,
            is24HourTime: is24HourTime,
            autoTimeZoneEnabled: false,
            timeZoneIdentifier: timeZoneIdentifier,
            timeZoneDisplayName: timeZoneIdentifier,
            timeZoneCityName: "London",
            regionIdentifier: regionIdentifier,
            regionDisplayName: regionIdentifier
        )
    }

    func readState() -> SystemTimeState { stateToReturn }
    func setAutoTime(_ enabled: Bool) throws {}
    func setNTPServer(_ server: String) throws {}
    func setManualDate(_ date: Date) throws {}
    func set24HourTime(_ enabled: Bool) throws {}
    func setAutoTimeZone(_ enabled: Bool) throws {}
    func setTimeZone(_ identifier: String) throws {}
    func setRegion(_ localeIdentifier: String) throws {}
}

@Suite("Formatting and Picker UX Tests")
struct FormattingAndPickerTests {
    /// 2026-11-28 14:30:05 UTC
    private static let afternoonDate: Date = {
        var comps = DateComponents()
        comps.calendar = Calendar(identifier: .gregorian)
        comps.timeZone = TimeZone(identifier: "UTC")
        comps.year = 2026
        comps.month = 11
        comps.day = 28
        comps.hour = 14
        comps.minute = 30
        comps.second = 5
        return comps.date!
    }()

    @Test("detailedDateTimeString enforces 12-hour format with AM/PM in 24h-default locales when 24h is off", arguments: ["en_GB", "de_DE"])
    @MainActor
    func detailedDateTime12HourIn24HourLocales(localeIdentifier: String) {
        let service = StubFormattingService(
            currentDate: Self.afternoonDate,
            is24HourTime: false,
            regionIdentifier: localeIdentifier
        )
        let viewModel = ClockWorkViewModel(
            service: service,
            startTimer: false,
            observeNotifications: false
        )

        let formatted = viewModel.detailedDateTimeString
        #expect(!formatted.contains("14:30"))
        #expect(formatted.contains("2:30:05"))
        #expect(
            formatted.localizedCaseInsensitiveContains("pm")
                || formatted.localizedCaseInsensitiveContains("nachm")
        )
    }

    @Test("detailedDateTimeString uses 24-hour format when 24h is on", arguments: ["en_US", "en_GB", "de_DE"])
    @MainActor
    func detailedDateTime24Hour(localeIdentifier: String) {
        let service = StubFormattingService(
            currentDate: Self.afternoonDate,
            is24HourTime: true,
            regionIdentifier: localeIdentifier
        )
        let viewModel = ClockWorkViewModel(
            service: service,
            startTimer: false,
            observeNotifications: false
        )

        let formatted = viewModel.detailedDateTimeString
        #expect(formatted.contains("14:30:05"))
    }

    @Test("allTimeZoneCities omits redundant continent suffix in cityDisplay")
    func timeZoneCitiesOmitContinentSuffix() {
        let cities = ClockWorkService.allTimeZoneCities(locale: Locale(identifier: "en_US"))
        let ny = cities.first { $0.id == "America/New_York" }
        #expect(ny?.cityDisplay == "New York")
        let tokyo = cities.first { $0.id == "Asia/Tokyo" }
        #expect(tokyo?.cityDisplay == "Tokyo")
    }
}
