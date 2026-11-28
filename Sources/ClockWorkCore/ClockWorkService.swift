import Foundation

/// Injectable dependencies and system file paths for `ClockWorkService`.
public struct ClockWorkEnvironment: Sendable {
    public static let live = ClockWorkEnvironment()

    public let shell: any ShellRunning
    public let sharedDefaultsSuiteName: String
    public let localtimePath: String
    public let autoTimeZonePlistPath: String
    public let timedPlistPath: String
    public let ntpConfPath: String

    public init(
        shell: any ShellRunning = SystemShellRunner(),
        sharedDefaultsSuiteName: String = "com.clockwork.shared",
        localtimePath: String = "/etc/localtime",
        autoTimeZonePlistPath: String = "/Library/Preferences/com.apple.timezone.auto.plist",
        timedPlistPath: String = "/private/var/db/timed/com.apple.timed.plist",
        ntpConfPath: String = "/etc/ntp.conf"
    ) {
        self.shell = shell
        self.sharedDefaultsSuiteName = sharedDefaultsSuiteName
        self.localtimePath = localtimePath
        self.autoTimeZonePlistPath = autoTimeZonePlistPath
        self.timedPlistPath = timedPlistPath
        self.ntpConfPath = ntpConfPath
    }
}

/// Protocol interface for reading and updating macOS time, time zone, 24-hour clock, and region settings.
public protocol ClockWorkServiceProtocol: Sendable {
    func readState() -> SystemTimeState
    func set24HourTime(_ enabled: Bool) throws
    func setRegion(_ localeIdentifier: String) throws
    func setAutoTime(_ enabled: Bool) throws
    func setNTPServer(_ server: String) throws
    func setManualDate(_ date: Date) throws
    func setAutoTimeZone(_ enabled: Bool) throws
    func setTimeZone(_ identifier: String) throws
}

/// Reads and updates macOS date, time, NTP, time zone, 24-hour clock, and region settings.
public struct ClockWorkService: ClockWorkServiceProtocol, Sendable {
    public static let commonNTPServers: [(label: String, host: String)] = [
        ("Apple", "time.apple.com"),
        ("Google", "time.google.com"),
        ("Cloudflare", "time.cloudflare.com"),
        ("NTP Pool", "pool.ntp.org"),
    ]

    private static let autoTimeEnabledDefaultsKey = "autoTimeEnabled"

    public let environment: ClockWorkEnvironment

    public init(environment: ClockWorkEnvironment = .live) {
        self.environment = environment
    }

    // MARK: - Reading State (No Admin Privileges)

    /// Reads the current system date/time, time zone, 24-hour preference, and region state without sudo.
    public func readState() -> SystemTimeState {
        let now = Date()
        let is24Hour = readIs24HourTime()
        let regionId = readRegionIdentifier()
        let activeLocale = Locale(identifier: regionId)
        let regionDisplay = displayNameForRegion(regionId)
        let tzId = readTimeZoneIdentifier()
        let tz = TimeZone(identifier: tzId) ?? TimeZone.autoupdatingCurrent
        let tzDisplay = tz.localizedName(for: tz.isDaylightSavingTime(for: now) ? .daylightSaving : .standard, locale: activeLocale)
            ?? tz.localizedName(for: .generic, locale: activeLocale)
            ?? tzId
        let cityDisplay = Self.cityName(fromTimeZoneIdentifier: tzId)
        let autoTZ = readAutoTimeZoneEnabled()
        let (autoTime, ntpServer) = readAutoTimeAndNTPServer()

        return SystemTimeState(
            autoTimeEnabled: autoTime,
            ntpServer: ntpServer,
            currentDate: now,
            is24HourTime: is24Hour,
            autoTimeZoneEnabled: autoTZ,
            timeZoneIdentifier: tzId,
            timeZoneDisplayName: tzDisplay,
            timeZoneCityName: cityDisplay,
            regionIdentifier: regionId,
            regionDisplayName: regionDisplay
        )
    }

    // MARK: - Unprivileged Writes (User Preferences)

    /// Sets the global 24-hour time preference (`AppleICUForce24HourTime`) without sudo.
    public func set24HourTime(_ enabled: Bool) throws {
        try environment.shell.run(
            "/usr/bin/defaults",
            arguments: ["write", "-g", "AppleICUForce24HourTime", "-bool", enabled ? "true" : "false"]
        )
        CFPreferencesSetValue(
            "AppleICUForce24HourTime" as CFString,
            enabled as CFBoolean,
            kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        CFPreferencesSynchronize(
            kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        postPreferenceNotification("AppleTimePreferencesChangedNotification")
        postPreferenceNotification("AppleDatePreferencesChangedNotification")
    }

    /// Sets the global system region (`AppleLocale`) without sudo.
    public func setRegion(_ localeIdentifier: String) throws {
        let trimmed = localeIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, isValidLocaleIdentifier(trimmed) else {
            throw ClockWorkError.invalidArgument("Invalid region/locale identifier: '\(localeIdentifier)'.")
        }

        try environment.shell.run(
            "/usr/bin/defaults",
            arguments: ["write", "-g", "AppleLocale", "-string", trimmed]
        )
        CFPreferencesSetValue(
            "AppleLocale" as CFString,
            trimmed as CFString,
            kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        CFPreferencesSynchronize(
            kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        postPreferenceNotification("AppleIntlPreferencesChangedNotification")
    }

    // MARK: - Privileged Writes (Touch ID / Password Prompt via osascript)

    /// Enables or disables automatic network time (`systemsetup -setusingnetworktime`).
    public func setAutoTime(_ enabled: Bool) throws {
        let flag = enabled ? "on" : "off"
        try environment.shell.runPrivileged("systemsetup -setusingnetworktime \(flag)")
        persistAutoTimeEnabled(enabled)
    }

    /// Sets the NTP time server (`systemsetup -setnetworktimeserver`).
    public func setNTPServer(_ server: String) throws {
        let trimmed = server.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !trimmed.contains(where: { $0.isWhitespace || $0.isNewline }) else {
            throw ClockWorkError.invalidArgument("Invalid NTP server hostname: '\(server)'.")
        }
        try environment.shell.runPrivileged("systemsetup -setnetworktimeserver \(ShellRunner.shellEscape(trimmed))")
    }

    /// Sets the manual system date and time (`systemsetup -setdate` and `-settime`), atomically disabling automatic network time.
    public func setManualDate(_ date: Date) throws {
        let tz = TimeZone(identifier: readTimeZoneIdentifier()) ?? TimeZone.autoupdatingCurrent
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.timeZone = tz
        dateFormatter.dateFormat = "MM:dd:yy"
        let dateString = dateFormatter.string(from: date)

        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "en_US_POSIX")
        timeFormatter.timeZone = tz
        timeFormatter.dateFormat = "HH:mm:ss"
        let timeString = timeFormatter.string(from: date)

        try environment.shell.runPrivileged(
            "systemsetup -setusingnetworktime off && systemsetup -setdate \(dateString) -settime \(timeString)"
        )
        persistAutoTimeEnabled(false)
    }

    /// Enables or disables automatic time zone detection.
    public func setAutoTimeZone(_ enabled: Bool) throws {
        let boolFlag = enabled ? "YES" : "NO"
        try environment.shell.runPrivileged(
            "defaults write /Library/Preferences/com.apple.timezone.auto Active -bool \(boolFlag) && (killall -HUP timed 2>/dev/null || true)"
        )
    }

    /// Sets the system time zone by IANA identifier (`systemsetup -settimezone`), atomically disabling automatic time zone.
    public func setTimeZone(_ identifier: String) throws {
        let trimmed = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard TimeZone(identifier: trimmed) != nil else {
            throw ClockWorkError.invalidArgument("Unknown time zone identifier: '\(identifier)'.")
        }
        try environment.shell.runPrivileged(
            "defaults write /Library/Preferences/com.apple.timezone.auto Active -bool NO && (killall -HUP timed 2>/dev/null || true) && systemsetup -settimezone \(ShellRunner.shellEscape(trimmed))"
        )
    }

    // MARK: - Catalogs

    /// Returns all known IANA time zones formatted with city display names and localized time zone names.
    public static func allTimeZoneCities(locale: Locale = .current) -> [TimeZoneCity] {
        let now = Date()
        return TimeZone.knownTimeZoneIdentifiers.compactMap { identifier in
            guard let tz = TimeZone(identifier: identifier) else { return nil }
            let cityDisplay = cityName(fromTimeZoneIdentifier: identifier)
            let tzName = tz.localizedName(
                for: tz.isDaylightSavingTime(for: now) ? .daylightSaving : .standard,
                locale: locale
            ) ?? tz.localizedName(for: .generic, locale: locale) ?? identifier
            return TimeZoneCity(id: identifier, cityDisplay: cityDisplay, timeZoneName: tzName)
        }
        .sorted { $0.cityDisplay.localizedCaseInsensitiveCompare($1.cityDisplay) == .orderedAscending }
    }

    /// Resolves the user's primary Display Language from `AppleLocale` or `AppleLanguages`, falling back to `"en"`.
    public static func primaryDisplayLanguage(appleLocale: String?, appleLanguages: [String]?) -> String {
        if let appleLocale, !appleLocale.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let lang = languageCode(fromLocaleIdentifier: appleLocale) {
            return lang
        }
        if let firstLanguage = appleLanguages?.first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }),
           let lang = languageCode(fromLocaleIdentifier: firstLanguage) {
            return lang
        }
        return "en"
    }

    /// Resolves the current user's primary Display Language from system preferences.
    public static func currentPrimaryDisplayLanguage() -> String {
        let appleLocale = (CFPreferencesCopyAppValue("AppleLocale" as CFString, kCFPreferencesAnyApplication) as? String)
            ?? UserDefaults.standard.string(forKey: "AppleLocale")
        let appleLanguages = (CFPreferencesCopyAppValue("AppleLanguages" as CFString, kCFPreferencesAnyApplication) as? [String])
            ?? (UserDefaults.standard.array(forKey: "AppleLanguages") as? [String])
            ?? Locale.preferredLanguages
        return primaryDisplayLanguage(appleLocale: appleLocale, appleLanguages: appleLanguages)
    }

    private static func languageCode(fromLocaleIdentifier identifier: String) -> String? {
        let trimmed = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let base = trimmed.split(separator: "@", maxSplits: 1).first.map(String.init) ?? trimmed
        if let code = Locale(identifier: base).language.languageCode?.identifier,
           !code.isEmpty,
           code.lowercased() != "posix",
           code.lowercased() != "c" {
            return code
        }
        let firstPart = base.split(whereSeparator: { $0 == "_" || $0 == "-" }).first.map(String.init)
        if let firstPart, !firstPart.isEmpty, firstPart.lowercased() != "posix", firstPart.lowercased() != "c" {
            return firstPart.lowercased()
        }
        return nil
    }

    /// Returns available System Region options (countries/territories) paired with the primary Display Language, sorted by display name.
    public static func allRegions(
        primaryLanguage: String? = nil,
        displayLocale: Locale = .current
    ) -> [RegionOption] {
        let language = primaryLanguage ?? currentPrimaryDisplayLanguage()
        let codes = Locale.Region.isoRegions
            .map(\.identifier)
            .filter { $0.count == 2 && $0.allSatisfy(\.isLetter) }

        var seen = Set<String>()
        var options: [RegionOption] = []
        options.reserveCapacity(codes.count)

        for code in codes {
            let upperCode = code.uppercased()
            guard !seen.contains(upperCode) else { continue }
            seen.insert(upperCode)
            let countryName = displayLocale.localizedString(forRegionCode: upperCode) ?? upperCode
            let id = "\(language)_\(upperCode)"
            options.append(
                RegionOption(
                    id: id,
                    regionCode: upperCode,
                    countryName: countryName,
                    displayName: "\(countryName) (\(upperCode))"
                )
            )
        }

        return options.sorted {
            $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }
    }

    // MARK: - Private Readers & Helpers

    private func readIs24HourTime() -> Bool {
        if let raw = CFPreferencesCopyAppValue("AppleICUForce24HourTime" as CFString, kCFPreferencesAnyApplication) {
            if let boolVal = parseBooleanPreference(raw) {
                return boolVal
            }
        }
        if let raw = UserDefaults.standard.object(forKey: "AppleICUForce24HourTime") {
            if let boolVal = parseBooleanPreference(raw) {
                return boolVal
            }
        }
        let format = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: Locale.current) ?? ""
        return (format.contains("H") || format.contains("k")) && !format.contains("a")
    }

    private func parseBooleanPreference(_ value: Any) -> Bool? {
        if let boolVal = value as? Bool {
            return boolVal
        }
        if let number = value as? NSNumber {
            return number.boolValue
        }
        if let string = value as? String {
            switch string.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "1", "true", "yes", "on": return true
            case "0", "false", "no", "off": return false
            default: return nil
            }
        }
        return nil
    }

    private func readRegionIdentifier() -> String {
        if let raw = CFPreferencesCopyAppValue("AppleLocale" as CFString, kCFPreferencesAnyApplication) as? String,
           !raw.isEmpty {
            return raw
        }
        if let raw = UserDefaults.standard.string(forKey: "AppleLocale"), !raw.isEmpty {
            return raw
        }
        return Locale.autoupdatingCurrent.identifier
    }

    private func displayNameForRegion(_ identifier: String) -> String {
        Locale.current.localizedString(forIdentifier: identifier) ?? identifier
    }

    private func readTimeZoneIdentifier() -> String {
        if let linkTarget = try? FileManager.default.destinationOfSymbolicLink(atPath: environment.localtimePath) {
            let prefixes = [
                "/var/db/timezone/zoneinfo/",
                "/private/var/db/timezone/zoneinfo/",
                "/usr/share/zoneinfo/",
            ]
            for prefix in prefixes where linkTarget.hasPrefix(prefix) {
                let candidate = String(linkTarget.dropFirst(prefix.count))
                if !candidate.isEmpty, TimeZone(identifier: candidate) != nil {
                    return candidate
                }
            }
        }
        return TimeZone.autoupdatingCurrent.identifier
    }

    private func readAutoTimeZoneEnabled() -> Bool {
        if let dict = NSDictionary(contentsOfFile: environment.autoTimeZonePlistPath),
           let active = dict["Active"],
           let parsed = parseBooleanPreference(active) {
            return parsed
        }
        if let dict = NSDictionary(contentsOfFile: environment.timedPlistPath),
           let enabled = dict["TMAutomaticTimeZoneEnabled"],
           let parsed = parseBooleanPreference(enabled) {
            return parsed
        }
        return false
    }

    private func readAutoTimeAndNTPServer() -> (Bool, String) {
        var ntpServer = "time.apple.com"
        var hasNtpServer = false

        if let ntpContents = try? String(contentsOfFile: environment.ntpConfPath, encoding: .utf8) {
            for line in ntpContents.split(whereSeparator: \.isNewline) {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty, !trimmed.hasPrefix("#") else { continue }
                let parts = trimmed.split(whereSeparator: \.isWhitespace)
                if parts.count >= 2, parts[0] == "server" {
                    let host = String(parts[1]).trimmingCharacters(in: CharacterSet(charactersIn: "."))
                    if !host.isEmpty {
                        ntpServer = host
                        hasNtpServer = true
                        break
                    }
                }
            }
        }

        if let timedDict = NSDictionary(contentsOfFile: environment.timedPlistPath),
           let enabled = timedDict["TMAutomaticTimeOnlyEnabled"],
           let parsed = parseBooleanPreference(enabled) {
            return (parsed, ntpServer)
        }

        if let persisted = readPersistedAutoTimeEnabled() {
            return (persisted, ntpServer)
        }

        return (hasNtpServer ? true : true, ntpServer)
    }

    private func persistAutoTimeEnabled(_ enabled: Bool) {
        UserDefaults(suiteName: environment.sharedDefaultsSuiteName)?
            .set(enabled, forKey: Self.autoTimeEnabledDefaultsKey)
    }

    private func readPersistedAutoTimeEnabled() -> Bool? {
        guard let defaults = UserDefaults(suiteName: environment.sharedDefaultsSuiteName),
              let raw = defaults.object(forKey: Self.autoTimeEnabledDefaultsKey) else {
            return nil
        }
        return parseBooleanPreference(raw)
    }

    private func postPreferenceNotification(_ name: String) {
        DistributedNotificationCenter.default().postNotificationName(
            NSNotification.Name(name),
            object: nil,
            userInfo: nil,
            deliverImmediately: true
        )
    }

    private func isValidLocaleIdentifier(_ identifier: String) -> Bool {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-@="))
        return identifier.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private static func cityName(fromTimeZoneIdentifier identifier: String) -> String {
        let components = identifier.split(separator: "/")
        let rawCity = components.last.map(String.init) ?? identifier
        return rawCity.replacingOccurrences(of: "_", with: " ")
    }

    private static func regionComponent(fromTimeZoneIdentifier identifier: String) -> String {
        let components = identifier.split(separator: "/")
        guard components.count >= 2 else { return "" }
        return components.dropLast().joined(separator: " / ").replacingOccurrences(of: "_", with: " ")
    }
}
