import Foundation

/// Snapshot of the current macOS date, time, time zone, and region settings.
public struct SystemTimeState: Codable, Sendable, Equatable {
    public var autoTimeEnabled: Bool
    public var ntpServer: String
    public var currentDate: Date
    public var is24HourTime: Bool
    public var autoTimeZoneEnabled: Bool
    public var timeZoneIdentifier: String
    public var timeZoneDisplayName: String
    public var timeZoneCityName: String
    public var regionIdentifier: String
    public var regionDisplayName: String

    public init(
        autoTimeEnabled: Bool,
        ntpServer: String,
        currentDate: Date,
        is24HourTime: Bool,
        autoTimeZoneEnabled: Bool,
        timeZoneIdentifier: String,
        timeZoneDisplayName: String,
        timeZoneCityName: String,
        regionIdentifier: String,
        regionDisplayName: String
    ) {
        self.autoTimeEnabled = autoTimeEnabled
        self.ntpServer = ntpServer
        self.currentDate = currentDate
        self.is24HourTime = is24HourTime
        self.autoTimeZoneEnabled = autoTimeZoneEnabled
        self.timeZoneIdentifier = timeZoneIdentifier
        self.timeZoneDisplayName = timeZoneDisplayName
        self.timeZoneCityName = timeZoneCityName
        self.regionIdentifier = regionIdentifier
        self.regionDisplayName = regionDisplayName
    }
}

/// A selectable time zone city entry backed by an IANA time zone identifier.
public struct TimeZoneCity: Identifiable, Hashable, Sendable {
    public let id: String
    public let cityDisplay: String
    public let timeZoneName: String

    public init(id: String, cityDisplay: String, timeZoneName: String) {
        self.id = id
        self.cityDisplay = cityDisplay
        self.timeZoneName = timeZoneName
    }
}

/// A selectable system region entry pairing a country/territory with the user's primary Display Language.
public struct RegionOption: Identifiable, Hashable, Sendable {
    public let id: String
    public let regionCode: String
    public let countryName: String
    public let displayName: String

    public init(id: String, regionCode: String = "", countryName: String = "", displayName: String) {
        self.id = id
        self.regionCode = regionCode
        self.countryName = countryName
        self.displayName = displayName
    }
}
