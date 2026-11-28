# Verify macOS Date, Time, Time Zone, and Region Read/Write APIs

Type: research
Status: resolved

## Question

How do the macOS commands and preference files currently used by `ClockWorkService` (`systemsetup`, `defaults write -g AppleLocale`, `defaults write -g AppleICUForce24HourTime`, `/etc/ntp.conf`, `/Library/Preferences/com.apple.timezone.auto.plist`, `/private/var/db/timed/com.apple.timed.plist`, and `/etc/localtime`) actually behave on this machine's macOS version?

Specifically:
1. Can `ClockWorkService.readState()` read `/private/var/db/timed/com.apple.timed.plist` and `/etc/ntp.conf` without root/TCC issues, or does it silently fall back to wrong defaults?
2. Do `systemsetup -setusingnetworktime`, `-setnetworktimeserver`, `-setdate`, `-settime`, and `-settimezone` work as expected on this macOS version, and are there any quirks (e.g., `timed` overriding changes or `systemsetup` deprecations)?
3. How does `defaults write -g AppleLocale` interact with System Settings → Language & Region and running apps?

## Answer

Verified on macOS `27.2.1` (Build `26B131`); see full findings in [01-macos-read-write-apis.md](../research/01-macos-read-write-apis.md).

1. **Unprivileged `readState()` & `com.apple.timed.plist`:**
   - `/etc/ntp.conf` (`server time.apple.com.`), `/Library/Preferences/com.apple.timezone.auto.plist` (`Active = true`), and `/etc/localtime` (`-> /var/db/timezone/zoneinfo/America/New_York`) are all readable without `sudo`.
   - `/private/var/db/timed` is `drwxr-x--- _timed:_timed`, so `/private/var/db/timed/com.apple.timed.plist` fails with `Permission denied` for non-root users. Consequently, `ClockWorkService.readAutoTimeAndNTPServer()` (`ClockWorkService.swift:291-297`) always gets `nil` and hits its fallback `return (hasNtpServer ? true : true, ntpServer)`, which unconditionally reports `autoTimeEnabled = true` even when network time is off.
2. **`systemsetup` behavior:**
   - All `systemsetup` commands (even `-getnetworktimeserver`, `-getusingnetworktime`, `-gettimezone`, and `-help`) require admin privileges and exit with `You need administrator access to run this tool... exiting!` when run unprivileged.
   - Privileged writes (`-setdate`/`-settime`, `-settimezone`) can be overridden by `timed` (`man timed`) unless automatic network time / automatic time zone is disabled first.
3. **`AppleLocale` vs `AppleLanguages` & `AppleICUForce24HourTime`:**
   - `AppleLocale` (`en_US`) controls ICU region/formatting (`Locale.current`), while `AppleLanguages` (`("en-US", "fa-US")`) controls UI localization. `defaults write -g AppleLocale` + `AppleIntlPreferencesChangedNotification` updates formatting for `Locale.autoupdatingCurrent`/notification-observing apps without changing UI language or companion region keys (`AppleMeasurementUnits`, `AppleTemperatureUnit`, `AppleFirstWeekday`).
   - `defaults read -g` also stores `AppleICUForce12HourTime = 0` alongside `AppleICUForce24HourTime = 1`.
