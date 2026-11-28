import Foundation
import Testing
@testable import ClockWorkCore

@Suite("Display Language & System Region Tests")
struct RegionAndLanguageTests {
    @Test("primaryDisplayLanguage resolves from AppleLocale, then AppleLanguages, falling back to en")
    func primaryDisplayLanguageResolution() {
        #expect(
            ClockWorkService.primaryDisplayLanguage(
                appleLocale: "fa_IR",
                appleLanguages: ["en-US"]
            ) == "fa"
        )
        #expect(
            ClockWorkService.primaryDisplayLanguage(
                appleLocale: "en-GB@rg=uszzzz",
                appleLanguages: ["fr-FR"]
            ) == "en"
        )
        #expect(
            ClockWorkService.primaryDisplayLanguage(
                appleLocale: nil,
                appleLanguages: ["de-DE", "en-US"]
            ) == "de"
        )
        #expect(
            ClockWorkService.primaryDisplayLanguage(
                appleLocale: "",
                appleLanguages: []
            ) == "en"
        )
        #expect(
            ClockWorkService.primaryDisplayLanguage(
                appleLocale: nil,
                appleLanguages: nil
            ) == "en"
        )
    }

    @Test("allRegions pairs ISO countries with primary Display Language and formats as Country (CODE)")
    func allRegionsPairsCountriesWithPrimaryLanguage() {
        let regions = ClockWorkService.allRegions(
            primaryLanguage: "fa",
            displayLocale: Locale(identifier: "en_US")
        )
        #expect(!regions.isEmpty)

        let ids = Set(regions.map(\.id))
        #expect(ids.count == regions.count)

        let gb = regions.first { $0.regionCode == "GB" }
        #expect(gb != nil)
        #expect(gb?.id == "fa_GB")
        #expect(gb?.countryName == "United Kingdom")
        #expect(gb?.displayName == "United Kingdom (GB)")

        // Should list countries/territories, not UN M.49 numeric macro-regions like "001"
        #expect(regions.allSatisfy { $0.regionCode.count == 2 && $0.regionCode.allSatisfy(\.isLetter) })
    }

    @Test("status readout formats date/time using the active Locale Identifier")
    func statusReadoutUsesActiveLocaleIdentifier() throws {
        let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)
        let deService = StubRegionService(
            state: SystemTimeState(
                autoTimeEnabled: true,
                ntpServer: "time.apple.com",
                currentDate: fixedDate,
                is24HourTime: true,
                autoTimeZoneEnabled: false,
                timeZoneIdentifier: "UTC",
                timeZoneDisplayName: "Coordinated Universal Time",
                timeZoneCityName: "UTC",
                regionIdentifier: "de_DE",
                regionDisplayName: "German (Germany)"
            )
        )
        let enService = StubRegionService(
            state: SystemTimeState(
                autoTimeEnabled: true,
                ntpServer: "time.apple.com",
                currentDate: fixedDate,
                is24HourTime: true,
                autoTimeZoneEnabled: false,
                timeZoneIdentifier: "UTC",
                timeZoneDisplayName: "Coordinated Universal Time",
                timeZoneCityName: "UTC",
                regionIdentifier: "en_US",
                regionDisplayName: "English (United States)"
            )
        )

        let deOutput = try ClockWorkCLI.run(arguments: ["status"], service: deService)
        let enOutput = try ClockWorkCLI.run(arguments: ["status"], service: enService)

        // Nov 14, 2023 in de_DE uses "14.11.2023" or "14. Nov 2023" whereas en_US uses "Nov 14, 2023"
        #expect(deOutput.contains("14"))
        #expect(enOutput.contains("Nov 14, 2023"))
        #expect(deOutput != enOutput)
    }

    @Test("resolveRegionIdentifier follows 5-step priority order")
    func cliRegionResolutionFiveStepPriority() throws {
        let regions = ClockWorkService.allRegions(
            primaryLanguage: "en",
            displayLocale: Locale(identifier: "en_US")
        )

        // 1. Exact full Locale Identifier match (even if Display Language differs from primary)
        #expect(try ClockWorkCLI.resolveRegionIdentifier("en_US", regions: regions) == "en_US")
        #expect(try ClockWorkCLI.resolveRegionIdentifier("fa_IR", regions: regions) == "fa_IR")
        #expect(try ClockWorkCLI.resolveRegionIdentifier("en-GB", regions: regions) == "en_GB")

        // 2. Exact ISO region code match ("US" -> "en_US", NOT "Australia")
        #expect(try ClockWorkCLI.resolveRegionIdentifier("US", regions: regions) == "en_US")
        #expect(try ClockWorkCLI.resolveRegionIdentifier("us", regions: regions) == "en_US")
        #expect(try ClockWorkCLI.resolveRegionIdentifier("gb", regions: regions) == "en_GB")

        // 3. Exact country/region display name match
        #expect(try ClockWorkCLI.resolveRegionIdentifier("United Kingdom", regions: regions) == "en_GB")
        #expect(try ClockWorkCLI.resolveRegionIdentifier("united states", regions: regions) == "en_US")

        // 4. Prefix match on region code, country name, or identifier
        #expect(try ClockWorkCLI.resolveRegionIdentifier("Germa", regions: regions) == "en_DE")

        // 5. Substring match on country name or identifier
        #expect(try ClockWorkCLI.resolveRegionIdentifier("Kingdom", regions: regions) == "en_GB")

        // Unmatched query throws
        #expect(throws: ClockWorkError.self) {
            _ = try ClockWorkCLI.resolveRegionIdentifier("nonexistent-region-xyz", regions: regions)
        }
    }
}

private final class StubRegionService: ClockWorkServiceProtocol, @unchecked Sendable {
    let state: SystemTimeState
    init(state: SystemTimeState) { self.state = state }
    func readState() -> SystemTimeState { state }
    func set24HourTime(_ enabled: Bool) throws {}
    func setRegion(_ localeIdentifier: String) throws {}
    func setAutoTime(_ enabled: Bool) throws {}
    func setNTPServer(_ server: String) throws {}
    func setManualDate(_ date: Date) throws {}
    func setAutoTimeZone(_ enabled: Bool) throws {}
    func setTimeZone(_ identifier: String) throws {}
}
