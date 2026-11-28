# macOS Date, Time, Time Zone, and Region Read/Write APIs

**Environment verified:**
- **OS:** macOS `27.2.1` (Build `26B131`) via `sw_vers`
- **Scope:** Read-only verification on local machine; no `sudo` writes or system setting mutations were performed.

---

## 1. File Readability & `ClockWorkService.readState()` Behavior

| Path | Permissions / Owner | Readable without `sudo`? | Observed Contents |
| :--- | :--- | :--- | :--- |
| `/private/var/db/timed` | `drwxr-x---` `_timed:_timed` | **No** (`Permission denied`) | Directory traversal blocked for standard users. |
| `/private/var/db/timed/com.apple.timed.plist` | Inside `_timed`-only dir | **No** (`Permission denied`) | Cannot be opened via `ls`, `plutil -p`, or `NSDictionary(contentsOfFile:)`. |
| `/etc/ntp.conf` | `-rw-r--r--@` `root:wheel` (23 B) | **Yes** | `server time.apple.com.` |
| `/Library/Preferences/com.apple.timezone.auto.plist` | `-rw-r--r--` `root:wheel` (54 B) | **Yes** | `{ "Active" => true }` |
| `/etc/localtime` | `lrwxr-xr-x` `root:wheel` | **Yes** | Symlink → `/var/db/timezone/zoneinfo/America/New_York` |

### Impact on `ClockWorkService.readState()` (`Sources/ClockWorkCore/ClockWorkService.swift`)
1. **`readAutoTimeAndNTPServer()` silently falls back to `true` (`autoTimeEnabled`):**
   - `/etc/ntp.conf` is readable without `sudo` and yields the configured NTP server (`time.apple.com`).
   - However, `NSDictionary(contentsOfFile: "/private/var/db/timed/com.apple.timed.plist")` **always returns `nil`** for an unprivileged user because `/private/var/db/timed` is `drwxr-x--- _timed:_timed`.
   - When `timedDict` is `nil`, line 297 executes `return (hasNtpServer ? true : true, ntpServer)` — which **unconditionally returns `true`** for `autoTimeEnabled`, even if automatic network time is actually turned off.
2. **`readAutoTimeZoneEnabled()` works via primary file:**
   - `/Library/Preferences/com.apple.timezone.auto.plist` is world-readable (`-rw-r--r--`), so `NSDictionary(contentsOfFile:)` succeeds (`Active = true`).
   - Its fallback to `/private/var/db/timed/com.apple.timed.plist` (`TMAutomaticTimeZoneEnabled`) would fail with `Permission denied` if `com.apple.timezone.auto.plist` were absent.
3. **`readTimeZoneIdentifier()` works:**
   - `/etc/localtime` is a world-readable symlink to `/var/db/timezone/zoneinfo/<IANA_ID>`.
4. **`defaults read com.apple.timed`:**
   - Returns `Error: Domain 'com.apple.timed' not found.` for the current user (the daemon's state lives in `/private/var/db/timed/com.apple.timed.plist`, not in user defaults).

---

## 2. `systemsetup` Behavior & `timed` Interaction

### Observed without `sudo`
Every `systemsetup` invocation without administrator privileges — including read-only queries and `-help` — exits immediately (exit code `0`) with:
```text
You need administrator access to run this tool... exiting!
```
Verified on:
- `systemsetup -getnetworktimeserver`
- `systemsetup -getusingnetworktime`
- `systemsetup -gettimezone`
- `systemsetup -help`

This confirms `systemsetup` cannot be used as an unprivileged fallback for `readState()`.

### Documented Behavior (`man systemsetup`, `man timed`) & `ClockWorkService` Implications
- **`systemsetup` requires admin privileges** (`SYSTEMSETUP(8)`: *"The systemsetup command requires at least 'admin' privileges to run."*). `ClockWorkService` invokes write subcommands via `ShellRunner.runPrivileged(...)`.
- **`-setdate` / `-settime` vs `timed`:** Per `TIMED(8)`, `timed` continuously maintains system clock accuracy via NTP. Setting date/time manually with `-setdate` / `-settime` while network time is enabled (`-setusingnetworktime on`) will be overridden by `timed` unless automatic network time is disabled first (`-setusingnetworktime off`).
- **`-settimezone` vs `com.apple.timezone.auto.plist`:** `-settimezone` updates `/etc/localtime`, which `timed` can override when `/Library/Preferences/com.apple.timezone.auto.plist` has `Active = true`.
- **`-setusingnetworktime` / `-setnetworktimeserver`:** `systemsetup` updates `/etc/ntp.conf` and signals/configures `timed`. Unlike `setAutoTimeZone(_:)`, `ClockWorkService.setAutoTime(_:)` and `setNTPServer(_:)` do not send `killall -HUP timed`. (Not executed in this read-only check.)

---

## 3. `AppleLocale`, `AppleLanguages`, and `AppleICUForce24HourTime`

### Observed Global Defaults (`defaults read -g`)
- `AppleLocale`: `"en_US"`
- `AppleLanguages`: `("en-US", "fa-US")`
- `AppleICUForce24HourTime`: `1` (note: `AppleICUForce12HourTime` is also present as `0`)
- System-level `/Library/Preferences/.GlobalPreferences` has `AppleLocale = "en_US"`, `AppleLanguages = ("en-US")`, `Country = US`.

### How `AppleLocale` vs `AppleLanguages` Works on macOS
- **`AppleLocale` (Region / Formatting Locale):** Controls ICU date, time, number, and currency formatting (`Locale.current` / `CFLocaleCopyCurrent()`). Writing `AppleLocale` via `defaults write -g AppleLocale -string <id>` + `CFPreferencesSetValue(..., kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)` + `CFPreferencesSynchronize` + `AppleIntlPreferencesChangedNotification` (as `ClockWorkService.setRegion(_:)` does) updates the user's region formatting preference without `sudo`.
  - **Caveat 1 (UI Language vs Region):** `AppleLanguages` controls preferred UI localization (`Bundle` / `Locale.preferredLanguages`). Changing `AppleLocale` does **not** change `AppleLanguages`.
  - **Caveat 2 (Companion Region Keys):** System Settings → Language & Region also manages companion keys in `-g` (`AppleMeasurementUnits`, `AppleMetricUnits`, `AppleTemperatureUnit`, `AppleFirstWeekday`, `Country`), which `defaults write -g AppleLocale` alone does not update.
  - **Caveat 3 (Running Apps):** Apps using `Locale.autoupdatingCurrent` or observing `NSLocale.currentLocaleDidChangeNotification` (posted via `AppleIntlPreferencesChangedNotification`) reflect the new `AppleLocale`; apps that cache `Locale.current` at launch require a relaunch to pick up the change.
- **`AppleICUForce24HourTime`:** `ClockWorkService.set24HourTime(_:)` writes `AppleICUForce24HourTime` (`-bool true/false`) and posts `AppleTimePreferencesChangedNotification` and `AppleDatePreferencesChangedNotification`. Note that `defaults read -g` on this machine also contains `AppleICUForce12HourTime = 0`; when toggling to 12-hour mode, `AppleICUForce24HourTime = 0` alone is checked by `ClockWorkService.readIs24HourTime()`, though System Settings manages both `AppleICUForce24HourTime` and `AppleICUForce12HourTime`.
