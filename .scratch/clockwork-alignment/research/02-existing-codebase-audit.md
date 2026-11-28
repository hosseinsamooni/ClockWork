# Existing ClockWork Codebase Audit

**Date:** 2026-11-27  
**Scope:** `Sources/ClockWorkCore/`, `Sources/ClockWorkApp/`, `Sources/clockwork-cli/`, `raycast-scripts/`, `Tests/`, and `scripts/build-app.sh`

---

## 1. Test Suite Results (`swift test`)

Executed `swift test` in `/Users/hosseinsamani/Projects/ClockWork`:

- **Exit code:** `0`
- **Build:** `0.84 sec`
- **Swift Testing (`ClockWorkCore Tests`):** **5 tests in 1 suite passed in 0.026 seconds** (`arm64e-apple-macos14.0`):
  1. `readState returns populated non-empty fields without sudo` — `Tests/ClockWorkCoreTests/ClockWorkCoreTests.swift:7-18`
  2. `allTimeZoneCities contains New York and has unique IDs` — `Tests/ClockWorkCoreTests/ClockWorkCoreTests.swift:20-32`
  3. `allRegions contains en_US and has unique IDs` — `Tests/ClockWorkCoreTests/ClockWorkCoreTests.swift:34-45`
  4. `shellEscape and appleScriptStringEscape handle special characters safely` — `Tests/ClockWorkCoreTests/ClockWorkCoreTests.swift:47-57`
  5. `CLI argument parsing handles all subcommands and rejects invalid ones` — `Tests/ClockWorkCoreTests/ClockWorkCoreTests.swift:59-97`
- **XCTest:** `0 tests, 0 failures`

### Test Coverage Gaps
- **No CLI execution tests:** `ClockWorkCLI.run`, `resolveTimeZoneIdentifier`, `resolveRegionIdentifier`, `formatStatus`, `filterTimeZones`, and `filterRegions` (`Sources/ClockWorkCore/CLICommand.swift:103-251`) are untested.
- **No service write or reader-fallback tests:** `set24HourTime`, `setRegion`, `setAutoTime`, `setNTPServer`, `setManualDate`, `setAutoTimeZone`, `setTimeZone`, and plist/file parsing in `ClockWorkService` (`Sources/ClockWorkCore/ClockWorkService.swift:48-146, 193-298`) have no unit tests.
- **No app / view-model tests:** `ClockWorkViewModel` (`Sources/ClockWorkApp/ClockWorkViewModel.swift`) — including `handleURL`, `detailedDateTimeString`, `menuBarTimeString`, `utcOffsetString`, and `performUpdate` — has no tests.
- **No error description tests:** `ClockWorkError.errorDescription` (`Sources/ClockWorkCore/ClockWorkError.swift:9-19`) is untested.

---

## 2. Control-by-Control Inventory (7 Date & Time Controls + System Region)

| # | Target Setting | App UI (`PopoverContentView.swift` & `ClockWorkViewModel.swift`) | Core (`ClockWorkService.swift`) | CLI (`CLICommand.swift`) | Raycast (`raycast-scripts/*.sh`) |
|---|---|---|---|---|---|
| 1 | **Set time and date automatically** | Toggle (`PopoverContentView.swift:163-169`) -> `viewModel.setAutoTime($0)` | `setAutoTime` (`:98-101`) runs `systemsetup -setusingnetworktime on\|off`; `readAutoTimeAndNTPServer` (`:271-298`) reads `TMAutomaticTimeOnlyEnabled` from `/private/var/db/timed/com.apple.timed.plist` | `auto-time <on\|off\|toggle>` (`:45-49, 120-123`) | `clockwork-toggle-auto-time.sh` (defaults to `toggle`, calls `clockwork://refresh`) |
| 2 | **Source** (NTP server) | Row + `"Set..."` / `"Close"` toggle + inline `ntpEditor` with 4 presets + TextField (`PopoverContentView.swift:174-201, 257-292`) -> `viewModel.setNTPServer` | `setNTPServer` (`:104-111`) runs `systemsetup -setnetworktimeserver`; reads `/etc/ntp.conf` (`:275-289`) | `ntp <server>` (`:51-55, 125-127`) | `clockwork-set-ntp.sh` (calls `clockwork://refresh`) |
| 3 | **Date and time** (manual) | Readout `detailedDateTimeString` (`:208-216`); when `!autoTimeEnabled`, shows `DatePicker` (`.date, .hourAndMinute`) + `"Apply"` (`:218-238`) -> `viewModel.setManualDate` | `setManualDate` (`:114-129`) runs `systemsetup -setdate MM:dd:yy -settime HH:mm:ss` | `datetime <YYYY-MM-DD HH:MM:SS>` (`:57-62, 129-131, 222-232`) | `clockwork-set-datetime.sh` (calls `clockwork://refresh`) |
| 4 | **24-hour time** | Toggle (`PopoverContentView.swift:245-253`) -> `viewModel.set24HourTime($0)` | `set24HourTime` (`:48-67`) writes `AppleICUForce24HourTime` via `defaults write -g` + `CFPreferencesSetValue` + distributed notifications; reads via `CFPreferencesCopyAppValue` / `UserDefaults` / `DateFormatter` (`:193-206`) | `24h <on\|off\|toggle>` (`:64-68, 133-136`) | `clockwork-toggle-24h.sh` (defaults to `toggle`, calls `clockwork://refresh`) |
| 5 | **Set time zone automatically using your current location** | Toggle (`PopoverContentView.swift:296-307`) -> `viewModel.setAutoTimeZone($0)` | `setAutoTimeZone` (`:132-137`) writes `/Library/Preferences/com.apple.timezone.auto Active -bool YES\|NO` + `killall -HUP timed`; reads `com.apple.timezone.auto.plist` then `com.apple.timed.plist` (`:257-269`) | `auto-tz <on\|off\|toggle>` (`:70-74, 138-141`) | `clockwork-toggle-auto-timezone.sh` (defaults to `toggle`, calls `clockwork://refresh`) |
| 6 | **Time zone** (readout) | Read-only row showing `timeZoneDisplayName` + `utcOffsetString` (`PopoverContentView.swift:311-328`) | `readState` (`:22-26`) resolves `/etc/localtime` symlink (`:240-255`) and `TimeZone.localizedName` | `status` outputs `Time Zone: <display> (<id>)` (`:247`) | `clockwork-status.sh` (`clockwork status`) |
| 7 | **Time zone city** | Button showing `timeZoneCityName` + chevron (`PopoverContentView.swift:332-356`), opens `SearchablePickerView` (`:22-42`) -> `viewModel.setTimeZone` | `setTimeZone` (`:140-146`) runs `systemsetup -settimezone`; `allTimeZoneCities()` (`:151-166`) | `timezone <iana-or-city>` (`:76-81, 143-146`) & `list-timezones [query]` (`:90-92, 153-155`) | `clockwork-set-timezone.sh` (calls `clockwork://refresh`) |
| 8 | **System Region** | `"Region"` card button showing `"\(regionDisplayName) (\(regionIdentifier))"` (`PopoverContentView.swift:360-388`), opens `SearchablePickerView` (`:43-64`) -> `viewModel.setRegion` | `setRegion` (`:70-93`) writes `AppleLocale` via `defaults write -g` + `CFPreferencesSetValue` + distributed notification; `allRegions()` (`:169-189`) | `region <locale-or-country>` (`:83-88, 148-151`) & `list-regions [query]` (`:94-96, 157-159`) | `clockwork-set-region.sh` (calls `clockwork://refresh`) |

---

## 3. Identified Bugs, Disabled-State Gaps, and Inconsistencies

### A. Disabled-State & Interaction Bugs
1. **`Time zone city` picker is not disabled when automatic time zone is ON:**  
   `PopoverContentView.swift:356` only disables the `"Time zone city"` button when `viewModel.isApplying`. When `viewModel.state.autoTimeZoneEnabled` is `true`, the user can still open the picker and invoke `systemsetup -settimezone`, even though macOS System Settings disables city selection while location-based automatic time zone is enabled.
2. **`Source` (`Set...`) button is not gated by `autoTimeEnabled`:**  
   `PopoverContentView.swift:186-195` only checks `.disabled(viewModel.isApplying)`. In macOS System Settings, the NTP `Source` control is disabled when `"Set time and date automatically"` is OFF. Also, `isEditingNTP` stays `true` if `autoTimeEnabled` is toggled off while editing.
3. **`Date and time` manual row disappears instead of showing disabled state, and `manualDate` is clobbered on refresh:**  
   - `PopoverContentView.swift:218` hides the `DatePicker` and `"Apply"` button completely when `autoTimeEnabled` is `true`.
   - `PopoverContentView.swift:223` limits `DatePicker` to `[.date, .hourAndMinute]` (no seconds), whereas `ClockWorkService.setManualDate` and `ClockWorkCLI` support `HH:mm:ss`.
   - `ClockWorkViewModel.refresh()` (`ClockWorkViewModel.swift:78-80`) unconditionally sets `manualDate = now` whenever `!isApplying`. Any `refresh()` (including the `onAppear` or `NSSystemClockDidChange` notification) resets the user's in-progress `DatePicker` draft.
   - `ClockWorkService.setManualDate` (`ClockWorkService.swift:114-129`) does not check or disable `autoTimeEnabled` before running `systemsetup -setdate ... -settime ...`, which fails if network time is active.

### B. State Reading & Formatting Bugs
4. **Dead fallback logic in `readAutoTimeAndNTPServer()`:**  
   In `Sources/ClockWorkCore/ClockWorkService.swift:297`:
   ```swift
   return (hasNtpServer ? true : true, ntpServer)
   ```
   Both branches of the ternary return `true`. If `/private/var/db/timed/com.apple.timed.plist` is missing or lacks `TMAutomaticTimeOnlyEnabled`, `autoTimeEnabled` is always reported as `true`.
5. **`detailedDateTimeString` ignores 12-hour override for 24-hour locales:**  
   In `Sources/ClockWorkApp/ClockWorkViewModel.swift:43-53`, when `state.is24HourTime` is `false`, `detailedDateTimeString` only sets `dateStyle = .medium` and `timeStyle = .medium` using `currentLocale`. For locales that default to 24-hour time (e.g., `en_GB`, `de_DE`), it continues to display 24-hour time even when `"24-hour time"` is toggled OFF (unlike `menuBarTimeString` at line 39, which explicitly uses `"h:mm a"`).
6. **Stale `Locale.current` after in-app region change:**  
   `ClockWorkViewModel` caches `timeZoneCities` and `regions` once in `init()` (`ClockWorkViewModel.swift:28-29`), and `ClockWorkService.readState()` (`ClockWorkService.swift:24-25, 236-238`) formats `timeZoneDisplayName` and `regionDisplayName` using `Locale.current` rather than `Locale(identifier: regionId)`.

### C. Picker Formatting & CLI Resolution Bugs
7. **Double parentheses and inconsistent `displayName` in Region picker:**  
   `ClockWorkService.allRegions()` (`ClockWorkService.swift:183`) constructs `RegionOption(id: id, displayName: "\(name) (\(id))")` (e.g., `"English (United States) (en_US)"`), whereas `SystemTimeState.regionDisplayName` (`:236-238`) returns just `name` without `(id)`. In `PopoverContentView.swift:47-53`, `SearchablePickerItem` uses `title: region.displayName` and `subtitle: nil`, displaying double parentheses in the title, while the main row (`:372`) appends `(\(regionIdentifier))` separately.
8. **Redundant region prefix in Time Zone City picker & no UTC offset:**  
   `ClockWorkService.allTimeZoneCities()` (`ClockWorkService.swift:158`) formats `cityDisplay` as `"\(city) (\(regionPart))"` (e.g., `"New York (America)"`), and `PopoverContentView.swift:29-30` shows `subtitle: "\(city.timeZoneName) • \(city.id)"`, repeating the continent/region in both lines and omitting UTC offset. `SearchablePickerView.swift` also does not scroll to `selectedID` on open.
9. **`resolveRegionIdentifier("US")` partial-match bug:**  
   In `Sources/ClockWorkCore/CLICommand.swift:178-188`, `resolveRegionIdentifier` checks exact `id` match, then falls back to `id.lowercased().contains(lower) || displayName.lowercased().contains(lower)` over alphabetically sorted `allRegions()`. A query like `"US"` matches `"Australia"` / `"Austria"` / `"Belarus"` (because `"australia"` contains `"us"`) before `"en_US"`.

### D. `clockwork://refresh` Syncing & Raycast Scripts
10. **URL handler wired too late in `MenuBarExtra`:**  
    In `Sources/ClockWorkApp/ClockWorkApp.swift:25-34`, `.onOpenURL` and `appDelegate.onOpenURL` are attached to `PopoverContentView` inside `MenuBarExtra`. Because `.menuBarExtraStyle(.window)` lazily constructs `PopoverContentView` only when the popover is first opened, `open -g "clockwork://refresh"` sent before the popover is ever opened is dropped — leaving the menu bar clock label (`viewModel.menuBarTimeString`) out of sync until the popover is opened or a system notification arrives.
11. **Raycast process check misses dev binary name:**  
    All 7 mutating scripts in `raycast-scripts/*.sh` check `pgrep -x ClockWork`, which matches the packaged `dist/ClockWork.app/Contents/MacOS/ClockWork` binary (`scripts/build-app.sh:56`) but not `ClockWorkApp` when launched via `swift run ClockWorkApp`.

### E. Error Handling
12. **Silent drop of concurrent UI updates:**  
    `ClockWorkViewModel.performUpdate` (`ClockWorkViewModel.swift:151`) has `guard !isApplying else { return }`, silently ignoring rapid consecutive actions.
13. **Silent read fallbacks:**  
    `ClockWorkService.readState()` swallows all file/plist read errors (`/etc/ntp.conf`, `/etc/localtime`, `/private/var/db/timed/com.apple.timed.plist`) without surfacing diagnostics, and `set24HourTime` / `setRegion` ignore the `Bool` return value of `CFPreferencesSynchronize`.
