# Plan Implementation and Refactoring Across ClockWork

Type: grilling
Status: resolved
Blocked by: 03, 04, 05

## Question

Now that the System Region model (`03`), auto/manual coupling and authorization UX (`04`), and menu bar / Raycast UX polish (`05`) are decided, what is the concrete file-by-file specification and refactoring plan for `ClockWorkCore`, `ClockWorkApp`, `clockwork-cli`, and `raycast-scripts/`?

Specifically:
- Which types, methods, and views in `Sources/ClockWorkCore/`, `Sources/ClockWorkApp/`, `Sources/clockwork-cli/`, and `raycast-scripts/` need to be added, refactored, or removed?
- Should we publish the consolidated specification to `.scratch/clockwork-alignment/spec.md` alongside the implementation plan?

## Answer

Consolidated specification published to [spec.md](../spec.md).

### File-by-File Refactoring Plan

1. **`Sources/ClockWorkCore/Models.swift`**
   - Update `TimeZoneCity.cityDisplay` doc/convention to represent the city name only (`"New York"`, without `" (America)"`).
   - Update `RegionOption` to carry `id` (`"<primaryLanguage>_<REGION>"`), `regionCode` (`"GB"`), `countryName` (`"United Kingdom"`), and `displayName` (`"United Kingdom (GB)"`).

2. **`Sources/ClockWorkCore/ShellRunner.swift`**
   - Extract `ShellRunning` protocol (`run(_:arguments:)` and `runPrivileged(_:)`) and `SystemShellRunner` (delegating to `ShellRunner.run` / `ShellRunner.runPrivileged`) so `ClockWorkService` can be tested without live `osascript` or `/usr/bin/defaults` calls.

3. **`Sources/ClockWorkCore/ClockWorkService.swift`**
   - Add `ClockWorkServiceProtocol` (`Sendable`) and `ClockWorkEnvironment` (file paths for `/etc/ntp.conf`, `/etc/localtime`, `/Library/Preferences/com.apple.timezone.auto.plist`, `/private/var/db/timed/com.apple.timed.plist`, plus `UserDefaults(suiteName: "com.clockwork.shared")` and `ShellRunning`).
   - Fix `readAutoTimeAndNTPServer()` dead ternary: read `com.apple.timed.plist` first, then fall back to persisted `autoTimeEnabled` in `UserDefaults(suiteName: "com.clockwork.shared")` (defaulting to `true` only if never recorded). Persist `autoTimeEnabled` in `setAutoTime(_:)` and `setManualDate(_:)`.
   - Update `setManualDate(_:)` and `setTimeZone(_:)` to auto-disable `autoTime` / `autoTimeZone` in the **same** `runPrivileged` call.
   - Update `readState()` to format `timeZoneDisplayName` and `regionDisplayName` using `Locale(identifier: regionId)` rather than `Locale.current`.
   - Add primary Display Language resolution (`AppleLocale` language prefix -> `AppleLanguages.first` -> `"en"`), update `allRegions()` to return Country/Region entries paired with the primary Display Language, and clean `allTimeZoneCities()` `cityDisplay` to omit the continent suffix.

4. **`Sources/ClockWorkCore/CLICommand.swift`**
   - Change `ClockWorkCLI.run(arguments:service:)` to accept `any ClockWorkServiceProtocol = ClockWorkService()`.
   - Fix `resolveRegionIdentifier(_:)` to follow the 5-step priority order: exact Locale Identifier -> exact ISO region code -> exact country name -> prefix match -> substring match.
   - Update `list-regions` formatting to output `<id>\t<displayName>`.

5. **`Sources/ClockWorkApp/ClockWorkApp.swift`**
   - Change `MenuBarExtra` label to icon-only `Image(systemName: "clock")`.
   - Wire `appDelegate.onOpenURL` at app launch (e.g., via `ClockWorkApp.init` or `MenuBarExtra` lifecycle, not inside lazy `PopoverContentView`) so `clockwork://refresh` works before the popover is first opened.

6. **`Sources/ClockWorkApp/ClockWorkViewModel.swift`**
   - Inject `any ClockWorkServiceProtocol = ClockWorkService()`.
   - Update `refresh()` to preserve `manualDate` whenever `state.autoTimeEnabled == false`, and sync `manualDate = now` only when `autoTimeEnabled == true` (or on `true -> false` transition / successful `setManualDate`).
   - Update `performUpdate` to treat `ClockWorkError.authorizationCancelled` as a quiet cancellation (clear/don't set `errorMessage`, refresh to actual state) and schedule a single ~1s delayed follow-up `refresh()` after privileged writes.
   - Fix `detailedDateTimeString` to enforce 12-hour format when `state.is24HourTime == false` even in 24h-default locales.
   - Refresh `timeZoneCities` / `regions` (or compute localized names dynamically) after `setRegion`.

7. **`Sources/ClockWorkApp/PopoverContentView.swift`**
   - Keep manual `DatePicker` + `Apply` always visible; disable when `viewModel.state.autoTimeEnabled || viewModel.isApplying`.
   - Disable `Source` (`Set...`) when `!viewModel.state.autoTimeEnabled || viewModel.isApplying`, and auto-close `isEditingNTP` when `autoTimeEnabled` becomes `false`.
   - Disable `Time zone city` button when `viewModel.state.autoTimeZoneEnabled || viewModel.isApplying`.
   - Format Time Zone City picker items as title `city.cityDisplay` (`"New York"`) and subtitle `"\(utcOffset) • \(city.id)"`, and Region picker items cleanly without double parentheses.

8. **`Sources/ClockWorkApp/SearchablePickerView.swift`**
   - Wrap `LazyVStack` in `ScrollViewReader`, tag rows with `.id(item.id)`, and call `proxy.scrollTo(selectedID, anchor: .center)` in `.onAppear`.

9. **`raycast-scripts/*.sh`**
   - Update all 7 mutating scripts to check `pgrep -x ClockWork >/dev/null || pgrep -x ClockWorkApp >/dev/null` before `open -g "clockwork://refresh"`.
   - Update `raycast-scripts/clockwork-set-region.sh` placeholder to `"e.g. GB, United Kingdom, or en_GB"`.

## Question

Now that the System Region model (`03`), auto/manual coupling and authorization UX (`04`), and menu bar / Raycast UX polish (`05`) are decided, what is the concrete file-by-file specification and refactoring plan for `ClockWorkCore`, `ClockWorkApp`, `clockwork-cli`, and `raycast-scripts/`?

Specifically:
- Which types, methods, and views in `Sources/ClockWorkCore/`, `Sources/ClockWorkApp/`, `Sources/clockwork-cli/`, and `raycast-scripts/` need to be added, refactored, or removed?
- Should we publish the consolidated specification to `.scratch/clockwork-alignment/spec.md` alongside the implementation plan?
