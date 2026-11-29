import Foundation
import Testing
@testable import ClockWorkCore

@Suite("Picker Search Engine Tests")
struct SearchEngineTests {
    private struct SampleItem: Equatable {
        let id: String
        let title: String
        let searchText: String
    }

    private let sampleCities: [SampleItem] = [
        SampleItem(id: "Pacific/Auckland", title: "Auckland", searchText: "Auckland UTC+13 NZDT New Zealand Daylight Time Pacific/Auckland"),
        SampleItem(id: "America/Los_Angeles", title: "Los Angeles", searchText: "Los Angeles UTC-8 PST Pacific Standard Time America/Los_Angeles"),
        SampleItem(id: "America/North_Dakota/New_Salem", title: "New Salem", searchText: "New Salem UTC-6 CST Central Standard Time America/North_Dakota/New_Salem"),
        SampleItem(id: "America/New_York", title: "New York", searchText: "New York UTC-5 EST Eastern Standard Time America/New_York"),
        SampleItem(id: "America/Sao_Paulo", title: "Sao Paulo", searchText: "Sao Paulo UTC-3 BRT Brasilia Standard Time America/Sao_Paulo"),
        SampleItem(id: "America/St_Johns", title: "St Johns", searchText: "St Johns UTC-3:30 NST Newfoundland Standard Time America/St_Johns"),
        SampleItem(id: "Asia/Tehran", title: "Tehran", searchText: "Tehran UTC+3:30 IRST Iran Standard Time Asia/Tehran"),
        SampleItem(id: "Asia/Tokyo", title: "Tokyo", searchText: "Tokyo UTC+9 JST Japan Standard Time Asia/Tokyo"),
    ]

    private func rank(_ query: String, in items: [SampleItem]? = nil) -> [SampleItem] {
        PickerSearchEngine.rank(
            items: items ?? sampleCities,
            query: query,
            title: \.title,
            secondaryText: \.searchText
        )
    }

    @Test("Empty or whitespace query returns original order")
    func emptyQueryPreservesOrder() {
        #expect(rank("") == sampleCities)
        #expect(rank("   \n ") == sampleCities)
    }

    @Test("Searching 'new' or 'New' or 'New York' ranks New York first ahead of secondary matches")
    func newYorkPrefixAndFullName() {
        for query in ["new", "New", "NEW", "New York", "new york", "newyork"] {
            let results = rank(query)
            #expect(results.first?.id == "America/New_York", "Expected New York first for '\(query)'")
        }
    }

    @Test("Minimal keystrokes: acronym, word-prefix, and fuzzy subsequence find New York and Los Angeles")
    func minimalKeystrokes() {
        #expect(rank("ny").first?.id == "America/New_York")
        #expect(rank("n y").first?.id == "America/New_York")
        #expect(rank("york").first?.id == "America/New_York")
        #expect(rank("nwyk").first?.id == "America/New_York")

        #expect(rank("la").first?.id == "America/Los_Angeles")
        #expect(rank("angeles").first?.id == "America/Los_Angeles")
    }

    @Test("Diacritic-insensitive matching works")
    func diacriticInsensitive() {
        let accented = [
            SampleItem(id: "America/Sao_Paulo", title: "São Paulo", searchText: "São Paulo America/Sao_Paulo"),
            SampleItem(id: "Europe/Zurich", title: "Zürich", searchText: "Zürich Europe/Zurich"),
        ]
        #expect(rank("sao paulo", in: accented).first?.id == "America/Sao_Paulo")
        #expect(rank("zurich", in: accented).first?.id == "Europe/Zurich")
    }

    @Test("Secondary field matching supports IANA IDs, abbreviations, and UTC offsets")
    func secondaryFields() {
        #expect(rank("est").contains { $0.id == "America/New_York" })
        #expect(rank("utc-5").first?.id == "America/New_York")
        #expect(rank("america new").first?.id == "America/New_York")
        #expect(rank("irst").first?.id == "Asia/Tehran")
    }

    @Test("Real catalog from ClockWorkService finds New York first for 'new' and 'New York'")
    func realCatalogNewYork() {
        let cities = ClockWorkService.allTimeZoneCities(locale: Locale(identifier: "en_US"))
        let forNew = PickerSearchEngine.rank(
            items: cities,
            query: "new",
            title: \.cityDisplay,
            secondaryText: { "\($0.cityDisplay) \($0.timeZoneName) \($0.id)" }
        )
        #expect(forNew.first?.id == "America/New_York")

        let forFull = PickerSearchEngine.rank(
            items: cities,
            query: "New York",
            title: \.cityDisplay,
            secondaryText: { "\($0.cityDisplay) \($0.timeZoneName) \($0.id)" }
        )
        #expect(forFull.first?.id == "America/New_York")
    }
}
