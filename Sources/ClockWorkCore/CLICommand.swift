import Foundation

/// Parsed representation of a `clockwork` CLI invocation.
public enum CLICommand: Equatable, Sendable {
    case status(json: Bool)
    case autoTime(ToggleAction)
    case ntp(String)
    case datetime(Date)
    case twentyFourHour(ToggleAction)
    case autoTimeZone(ToggleAction)
    case timeZone(String)
    case region(String)
    case listTimeZones(query: String?)
    case listRegions(query: String?)
    case help

    public enum ToggleAction: String, Equatable, Sendable {
        case on
        case off
        case toggle
    }
}

/// Parses and executes `clockwork` CLI commands.
public enum ClockWorkCLI {
    public static func parse(arguments: [String]) throws -> CLICommand {
        guard let subcommand = arguments.first?.lowercased() else {
            return .help
        }

        let rest = Array(arguments.dropFirst())
        switch subcommand {
        case "help", "-h", "--help":
            return .help

        case "status":
            if rest.isEmpty {
                return .status(json: false)
            }
            if rest == ["--json"] {
                return .status(json: true)
            }
            throw ClockWorkError.invalidArgument("Unknown options for 'status': \(rest.joined(separator: " "))")

        case "auto-time":
            guard rest.count == 1, let action = CLICommand.ToggleAction(rawValue: rest[0].lowercased()) else {
                throw ClockWorkError.invalidArgument("Usage: clockwork auto-time <on|off|toggle>")
            }
            return .autoTime(action)

        case "ntp":
            guard rest.count == 1, !rest[0].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw ClockWorkError.invalidArgument("Usage: clockwork ntp <server>")
            }
            return .ntp(rest[0])

        case "datetime":
            let dateString = rest.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !dateString.isEmpty, let date = parseDateTime(dateString) else {
                throw ClockWorkError.invalidArgument("Usage: clockwork datetime <YYYY-MM-DD HH:MM:SS>")
            }
            return .datetime(date)

        case "24h":
            guard rest.count == 1, let action = CLICommand.ToggleAction(rawValue: rest[0].lowercased()) else {
                throw ClockWorkError.invalidArgument("Usage: clockwork 24h <on|off|toggle>")
            }
            return .twentyFourHour(action)

        case "auto-tz":
            guard rest.count == 1, let action = CLICommand.ToggleAction(rawValue: rest[0].lowercased()) else {
                throw ClockWorkError.invalidArgument("Usage: clockwork auto-tz <on|off|toggle>")
            }
            return .autoTimeZone(action)

        case "timezone":
            let query = rest.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else {
                throw ClockWorkError.invalidArgument("Usage: clockwork timezone <iana-or-city>")
            }
            return .timeZone(query)

        case "region":
            let query = rest.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else {
                throw ClockWorkError.invalidArgument("Usage: clockwork region <locale-or-country>")
            }
            return .region(query)

        case "list-timezones":
            let query = rest.isEmpty ? nil : rest.joined(separator: " ")
            return .listTimeZones(query: query)

        case "list-regions":
            let query = rest.isEmpty ? nil : rest.joined(separator: " ")
            return .listRegions(query: query)

        default:
            throw ClockWorkError.invalidArgument("Unknown subcommand '\(subcommand)'. Run 'clockwork help' for usage.")
        }
    }

    public static func run(arguments: [String], service: any ClockWorkServiceProtocol = ClockWorkService()) throws -> String {
        let command = try parse(arguments: arguments)
        switch command {
        case .help:
            return usageText

        case .status(let json):
            let state = service.readState()
            if json {
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                encoder.dateEncodingStrategy = .iso8601
                let data = try encoder.encode(state)
                return String(data: data, encoding: .utf8) ?? "{}"
            }
            return formatStatus(state)

        case .autoTime(let action):
            let next = resolveToggle(action, current: service.readState().autoTimeEnabled)
            try service.setAutoTime(next)
            return "Automatic time: \(next ? "on" : "off")"

        case .ntp(let server):
            try service.setNTPServer(server)
            return "NTP server set to \(server)"

        case .datetime(let date):
            try service.setManualDate(date)
            return "Date & time updated."

        case .twentyFourHour(let action):
            let next = resolveToggle(action, current: service.readState().is24HourTime)
            try service.set24HourTime(next)
            return "24-hour time: \(next ? "on" : "off")"

        case .autoTimeZone(let action):
            let next = resolveToggle(action, current: service.readState().autoTimeZoneEnabled)
            try service.setAutoTimeZone(next)
            return "Automatic time zone: \(next ? "on" : "off")"

        case .timeZone(let query):
            let identifier = try resolveTimeZoneIdentifier(query)
            try service.setTimeZone(identifier)
            return "Time zone set to \(identifier)"

        case .region(let query):
            let identifier = try resolveRegionIdentifier(query)
            try service.setRegion(identifier)
            return "Region set to \(identifier)"

        case .listTimeZones(let query):
            let cities = filterTimeZones(query: query)
            return cities.map { "\($0.id)\t\($0.cityDisplay)\t\($0.timeZoneName)" }.joined(separator: "\n")

        case .listRegions(let query):
            let regions = filterRegions(query: query)
            return regions.map { "\($0.id)\t\($0.displayName)" }.joined(separator: "\n")
        }
    }

    public static func resolveTimeZoneIdentifier(_ query: String) throws -> String {
        if TimeZone(identifier: query) != nil {
            return query
        }
        let lower = query.lowercased()
        let cities = ClockWorkService.allTimeZoneCities()
        if let exact = cities.first(where: { $0.id.lowercased() == lower || $0.cityDisplay.lowercased() == lower }) {
            return exact.id
        }
        if let partial = cities.first(where: { $0.id.lowercased().contains(lower) || $0.cityDisplay.lowercased().contains(lower) }) {
            return partial.id
        }
        throw ClockWorkError.invalidArgument("No time zone matching '\(query)'.")
    }

    public static func resolveRegionIdentifier(
        _ query: String,
        regions: [RegionOption] = ClockWorkService.allRegions()
    ) throws -> String {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw ClockWorkError.invalidArgument("No region matching '\(query)'.")
        }
        let lower = trimmed.lowercased()
        let normalized = trimmed.replacingOccurrences(of: "-", with: "_")
        let normalizedLower = normalized.lowercased()

        // 1. Exact full Locale Identifier match (e.g., "en_US", "fa_IR", "en-GB")
        if let exactRegionId = regions.first(where: { $0.id.lowercased() == normalizedLower }) {
            return exactRegionId.id
        }
        if normalized.contains("_"),
           let availableMatch = Locale.availableIdentifiers
            .map({ $0.replacingOccurrences(of: "-", with: "_") })
            .first(where: { $0.lowercased() == normalizedLower }) {
            return availableMatch
        }

        // 2. Exact ISO region code match (e.g., "US" -> "<primaryLanguage>_US")
        if let exactCode = regions.first(where: { $0.regionCode.lowercased() == lower }) {
            return exactCode.id
        }

        // 3. Exact country/region display name match (e.g., "United Kingdom")
        if let exactName = regions.first(where: {
            $0.countryName.lowercased() == lower || $0.displayName.lowercased() == lower
        }) {
            return exactName.id
        }

        // 4. Prefix match on region code, country name, or identifier
        if let prefixMatch = regions.first(where: {
            $0.regionCode.lowercased().hasPrefix(lower)
                || $0.countryName.lowercased().hasPrefix(lower)
                || $0.id.lowercased().hasPrefix(normalizedLower)
        }) {
            return prefixMatch.id
        }

        // 5. Substring match on country name, display name, or identifier
        if let substringMatch = regions.first(where: {
            $0.countryName.lowercased().contains(lower)
                || $0.displayName.lowercased().contains(lower)
                || $0.id.lowercased().contains(normalizedLower)
        }) {
            return substringMatch.id
        }

        throw ClockWorkError.invalidArgument("No region matching '\(query)'.")
    }

    private static func resolveToggle(_ action: CLICommand.ToggleAction, current: Bool) -> Bool {
        switch action {
        case .on: return true
        case .off: return false
        case .toggle: return !current
        }
    }

    private static func filterTimeZones(query: String?) -> [TimeZoneCity] {
        let all = ClockWorkService.allTimeZoneCities()
        guard let query = query?.trimmingCharacters(in: .whitespacesAndNewlines), !query.isEmpty else {
            return all
        }
        let lower = query.lowercased()
        return all.filter {
            $0.id.lowercased().contains(lower)
                || $0.cityDisplay.lowercased().contains(lower)
                || $0.timeZoneName.lowercased().contains(lower)
        }
    }

    private static func filterRegions(query: String?) -> [RegionOption] {
        let all = ClockWorkService.allRegions()
        guard let query = query?.trimmingCharacters(in: .whitespacesAndNewlines), !query.isEmpty else {
            return all
        }
        let lower = query.lowercased()
        return all.filter {
            $0.id.lowercased().contains(lower)
                || $0.regionCode.lowercased().contains(lower)
                || $0.countryName.lowercased().contains(lower)
                || $0.displayName.lowercased().contains(lower)
        }
    }

    private static func parseDateTime(_ value: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.autoupdatingCurrent
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        if let date = formatter.date(from: value) {
            return date
        }
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return formatter.date(from: value)
    }

    private static func formatStatus(_ state: SystemTimeState) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: state.regionIdentifier)
        formatter.timeZone = TimeZone(identifier: state.timeZoneIdentifier) ?? .autoupdatingCurrent
        formatter.dateStyle = .medium
        formatter.timeStyle = .medium

        return """
        Automatic Time:      \(state.autoTimeEnabled ? "on" : "off")
        NTP Server:          \(state.ntpServer)
        Current Date/Time:   \(formatter.string(from: state.currentDate))
        24-Hour Time:        \(state.is24HourTime ? "on" : "off")
        Automatic Time Zone: \(state.autoTimeZoneEnabled ? "on" : "off")
        Time Zone:           \(state.timeZoneDisplayName) (\(state.timeZoneIdentifier))
        Time Zone City:      \(state.timeZoneCityName)
        System Region:       \(state.regionDisplayName) (\(state.regionIdentifier))
        """
    }

    public static let usageText = """
    Usage: clockwork <command> [arguments]

    Commands:
      status [--json]                  Show current date, time, time zone, and region settings
      auto-time <on|off|toggle>        Enable or disable automatic network time
      ntp <server>                     Set the NTP server hostname
      datetime <YYYY-MM-DD HH:MM:SS>   Set manual date and time
      24h <on|off|toggle>              Enable or disable 24-hour clock
      auto-tz <on|off|toggle>          Enable or disable automatic time zone
      timezone <iana-or-city>          Set the system time zone
      region <locale-or-country>       Set the system region
      list-timezones [query]           List available time zone cities
      list-regions [query]             List available system regions
      help                             Show this help message
    """
}
