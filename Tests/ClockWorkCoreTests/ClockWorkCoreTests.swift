import Foundation
import Testing
@testable import ClockWorkCore

@Suite("ClockWorkCore Tests")
struct ClockWorkCoreTests {
    @Test("readState returns populated non-empty fields without sudo")
    func readStatePopulatesFields() {
        let service = ClockWorkService()
        let state = service.readState()

        #expect(!state.ntpServer.isEmpty)
        #expect(!state.timeZoneIdentifier.isEmpty)
        #expect(!state.timeZoneDisplayName.isEmpty)
        #expect(!state.timeZoneCityName.isEmpty)
        #expect(!state.regionIdentifier.isEmpty)
        #expect(!state.regionDisplayName.isEmpty)
    }

    @Test("allTimeZoneCities contains New York and has unique IDs")
    func allTimeZoneCitiesContainsExpected() {
        let cities = ClockWorkService.allTimeZoneCities()
        #expect(!cities.isEmpty)

        let ids = Set(cities.map(\.id))
        #expect(ids.count == cities.count)

        let ny = cities.first { $0.id == "America/New_York" }
        #expect(ny != nil)
        #expect(ny?.cityDisplay.contains("New York") == true)
        #expect(ny?.timeZoneName.isEmpty == false)
    }

    @Test("allRegions contains US and has unique IDs")
    func allRegionsContainsExpected() {
        let regions = ClockWorkService.allRegions()
        #expect(!regions.isEmpty)

        let ids = Set(regions.map(\.id))
        #expect(ids.count == regions.count)

        let us = regions.first { $0.regionCode == "US" }
        #expect(us != nil)
        #expect(us?.displayName.contains("(US)") == true)
    }

    @Test("shellEscape and appleScriptStringEscape handle special characters safely")
    func escapingHandlesSpecialCharacters() {
        #expect(ShellRunner.shellEscape("time.apple.com") == "'time.apple.com'")
        #expect(ShellRunner.shellEscape("it's a test") == "'it'\\''s a test'")
        #expect(ShellRunner.shellEscape("$(rm -rf /)") == "'$(rm -rf /)'")

        #expect(
            ShellRunner.appleScriptStringEscape(#"echo "hello" && echo \path"#)
                == #"echo \"hello\" && echo \\path"#
        )
    }

    @Test("CLI argument parsing handles all subcommands and rejects invalid ones")
    func cliArgumentParsing() throws {
        #expect(try ClockWorkCLI.parse(arguments: []) == .help)
        #expect(try ClockWorkCLI.parse(arguments: ["help"]) == .help)
        #expect(try ClockWorkCLI.parse(arguments: ["status"]) == .status(json: false))
        #expect(try ClockWorkCLI.parse(arguments: ["status", "--json"]) == .status(json: true))
        #expect(try ClockWorkCLI.parse(arguments: ["auto-time", "on"]) == .autoTime(.on))
        #expect(try ClockWorkCLI.parse(arguments: ["auto-time", "toggle"]) == .autoTime(.toggle))
        #expect(try ClockWorkCLI.parse(arguments: ["ntp", "time.cloudflare.com"]) == .ntp("time.cloudflare.com"))
        #expect(try ClockWorkCLI.parse(arguments: ["24h", "off"]) == .twentyFourHour(.off))
        #expect(try ClockWorkCLI.parse(arguments: ["auto-tz", "on"]) == .autoTimeZone(.on))
        #expect(try ClockWorkCLI.parse(arguments: ["timezone", "America/New_York"]) == .timeZone("America/New_York"))
        #expect(try ClockWorkCLI.parse(arguments: ["region", "en_US"]) == .region("en_US"))
        #expect(try ClockWorkCLI.parse(arguments: ["list-timezones", "Tokyo"]) == .listTimeZones(query: "Tokyo"))
        #expect(try ClockWorkCLI.parse(arguments: ["list-regions"]) == .listRegions(query: nil))

        if case .datetime(let parsedDate) = try ClockWorkCLI.parse(arguments: ["datetime", "2026-11-27", "14:30:00"]) {
            let cal = Calendar.current
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: parsedDate)
            #expect(comps.year == 2026)
            #expect(comps.month == 11)
            #expect(comps.day == 27)
            #expect(comps.hour == 14)
            #expect(comps.minute == 30)
            #expect(comps.second == 0)
        } else {
            Issue.record("Expected .datetime command")
        }

        #expect(throws: ClockWorkError.self) {
            _ = try ClockWorkCLI.parse(arguments: ["unknown-cmd"])
        }
        #expect(throws: ClockWorkError.self) {
            _ = try ClockWorkCLI.parse(arguments: ["auto-time", "maybe"])
        }
        #expect(throws: ClockWorkError.self) {
            _ = try ClockWorkCLI.parse(arguments: ["datetime", "not-a-date"])
        }
    }
}
