# ClockWork Alignment Specification

Consolidated specification for `ClockWork` (`ClockWorkCore`, `ClockWorkApp`, `clockwork-cli`, and `raycast-scripts/`), synthesized from `01`–`06`.

---

## 1. Scope & Domain Model

See [GLOSSARY.md](../../GLOSSARY.md) for canonical terms:
- **System Region**: Country or territory selected for formatting dates, times, numbers, and currency, independent of **Display Language**.
- **Display Language**: Primary language used for UI text, preserved when changing the **System Region**.
- **Locale Identifier**: Combined language-and-region code (e.g., `en_US`, `en_GB`) pairing a **Display Language** with a **System Region**.

### In-Scope Controls (8 Total)
1. **Set time and date automatically** (`autoTimeEnabled`)
2. **Source** (`ntpServer`)
3. **Date and time** (`currentDate` / manual set)
4. **24-hour time** (`is24HourTime`)
5. **Set time zone automatically using your current location** (`autoTimeZoneEnabled`)
6. **Time zone** (read-only readout: `timeZoneDisplayName`, UTC offset, `timeZoneIdentifier`)
7. **Time zone city** (`timeZoneIdentifier` / `timeZoneCityName`)
8. **System Region** (`regionIdentifier` / `regionDisplayName`)

### Out of Scope
- Rebuilding `ClockWork` from scratch.
- Full TypeScript/Node Raycast Extension (keep Raycast Script Commands).
- Background privileged helper daemon or passwordless `sudoers`.
- Other Language & Region sub-settings (temperature unit, measurement system, first day of week, custom number/date formats).
- Multi-setting Raycast presets/profiles.

---

## 2. System Behavior & Coupling Rules

### 2.1 Menu Bar UI Disabled-State Coupling
Mirror macOS System Settings by keeping all 8 controls visible:
- **Source (`ntpServer`)**: enabled only when `autoTimeEnabled == true && !isApplying`. If `autoTimeEnabled` becomes `false`, `isEditingNTP` automatically closes.
- **Date and time (manual `DatePicker` + `Apply`)**: always visible; enabled only when `autoTimeEnabled == false && !isApplying`.
  - `ClockWorkViewModel.refresh()` only syncs `manualDate = now` when `autoTimeEnabled == true` (preserving the user's in-progress `DatePicker` draft while `autoTimeEnabled == false`).
  - `manualDate` also syncs to `now` when `autoTimeEnabled` transitions `true -> false` or after `setManualDate` succeeds.
- **Time zone city (picker button)**: enabled only when `autoTimeZoneEnabled == false && !isApplying`.

### 2.2 CLI & Raycast Auto-Disable Coupling
- `setManualDate(_:)` automatically disables automatic network time in the **same** single `osascript` admin prompt:
  `systemsetup -setusingnetworktime off && systemsetup -setdate <MM:dd:yy> -settime <HH:mm:ss>`
- `setTimeZone(_:)` automatically disables automatic time zone in the **same** single `osascript` admin prompt:
  `defaults write /Library/Preferences/com.apple.timezone.auto Active -bool NO && (killall -HUP timed 2>/dev/null || true) && systemsetup -settimezone <id>`

### 2.3 `autoTimeEnabled` Fallback Persistence
- `/private/var/db/timed/com.apple.timed.plist` is `root`/`_timed`-only (`0600`), so `readAutoTimeAndNTPServer()` cannot read `TMAutomaticTimeOnlyEnabled` without root.
- `ClockWorkService` persists the last-known `autoTimeEnabled` boolean in a shared `UserDefaults(suiteName: "com.clockwork.shared")` domain (injectable in `init` for tests):
  - Updated on `setAutoTime(_:)` (`enabled`) and `setManualDate(_:)` (`false`).
  - Used as fallback when `com.apple.timed.plist` is unreadable; defaults to `true` only if never recorded.

### 2.4 Cancelled Authorization & `timed` Lag
- **Menu bar app**: `ClockWorkError.authorizationCancelled` is treated as a quiet cancellation — `ClockWorkViewModel` refreshes/reverts to actual system state without setting `errorMessage`. Real errors (`invalidArgument`, `commandFailed`) still populate `errorMessage`.
- **CLI / Raycast**: Exit non-zero with `"Administrator authorization was cancelled."`.
- **Post-write refresh**: After privileged writes in `ClockWorkViewModel`, run an immediate `refresh()` plus a single delayed follow-up `refresh()` (~1 second) to catch `timed` daemon updates. CLI and Raycast remain synchronous.

### 2.5 System Region Model & Matching
- **Primary Display Language**: Resolved from `AppleLocale` (language prefix) or `AppleLanguages.first`, falling back to `"en"`.
- **UI Picker (`allRegions()`)**: Lists Countries/Regions (`Locale.Region.isoRegions` / `Locale.isoRegionCodes`) paired with the user's primary Display Language (`id: "<primaryLanguage>_<REGION>"`, `regionCode: "<REGION>"`, `countryName: "<Localized Country>"`, `displayName: "<Localized Country> (<REGION>)"`). Selecting a row writes `<primaryLanguage>_<REGION>` to `AppleLocale`.
- **CLI & Raycast (`resolveRegionIdentifier(_:)`)**: Accepts both country/region inputs (`US`, `GB`, `United Kingdom`) and explicit full Locale Identifiers (`en_US`, `fa_IR`). Resolution order:
  1. Exact full Locale Identifier match (e.g., `en_US`, `fa_IR`)
  2. Exact ISO region code match (e.g., `US` → `<primaryLanguage>_US`)
  3. Exact country/region display name match (e.g., `United States`)
  4. Prefix match on region code, country name, or identifier
  5. Substring match on country name or identifier

### 2.6 Menu Bar & Picker UX
- **Menu bar label**: Icon-only (`Image(systemName: "clock")`), no live clock text in the menu bar.
- **`detailedDateTimeString`**: Enforces 12-hour format when `is24HourTime == false` even in 24h-default locales (e.g., `en_GB`, `de_DE`) using `setLocalizedDateFormatFromTemplate("yMMMdhmms")` (or `"yMMMdjjmmss"` / explicit `hh:mm:ss a` / `HH:mm:ss` template), and `yMMMdHHmmss` when `is24HourTime == true`.
- **Time Zone City picker**: Title `"New York"` (no redundant `"(America)"`), subtitle `"UTC-5 • America/New_York"` (dynamic offset for current date).
- **`SearchablePickerView`**: Uses `ScrollViewReader` to scroll to `selectedID` on open.
- **URL handling (`clockwork://refresh`)**: `appDelegate.onOpenURL` is wired at launch in `ClockWorkApp.init` / `.task` / `onAppear` on the `App` / `MenuBarExtra` lifecycle (not inside the lazy `PopoverContentView`), so URL events before the first popover open are handled.
- **Raycast scripts**: Mutating scripts check `pgrep -x ClockWork || pgrep -x ClockWorkApp` before firing `open -g "clockwork://refresh"`; `clockwork-set-region.sh` uses placeholder `"e.g. GB, United Kingdom, or en_GB"`.

---

## 3. Target Architecture & File Contracts

| Target | File | Key Responsibilities / Changes |
|---|---|---|
| `ClockWorkCore` | `Models.swift` | Clean `TimeZoneCity` (`cityDisplay` without continent suffix); enrich `RegionOption` with `regionCode` & `countryName`. |
| `ClockWorkCore` | `ShellRunner.swift` | Add `ShellRunning` protocol + `SystemShellRunner` default implementation for injectable command execution. |
| `ClockWorkCore` | `ClockWorkService.swift` | Add `ClockWorkServiceProtocol` & `ClockWorkEnvironment` (paths + `UserDefaults` suite `"com.clockwork.shared"` + `ShellRunning`); fix `autoTimeEnabled` fallback; atomic auto-disable in `setManualDate` & `setTimeZone`; primary Display Language helper; Country/Region `allRegions()`; `Locale(identifier: regionId)` formatting in `readState()`. |
| `ClockWorkCore` | `CLICommand.swift` | Accept `ClockWorkServiceProtocol` in `run(arguments:service:)`; fix `resolveRegionIdentifier` 5-step priority order; update `list-regions` output. |
| `ClockWorkCore` | `ClockWorkViewModel.swift` | Move `ClockWorkViewModel` from `ClockWorkApp` into `ClockWorkCore` for unit testability; inject `ClockWorkServiceProtocol`; preserve `manualDate` when `!autoTimeEnabled`; quiet cancellation on `authorizationCancelled`; 1s delayed follow-up `refresh()` after privileged writes; fix `detailedDateTimeString` 12h/24h formatting; refresh `timeZoneCities`/`regions` on region change. |
| `ClockWorkApp` | `ClockWorkApp.swift` | Icon-only `MenuBarExtra` label; wire `appDelegate.onOpenURL` at app launch rather than inside lazy `PopoverContentView`. |
| `ClockWorkApp` | `PopoverContentView.swift` | Keep manual `DatePicker` + `Apply` always visible and disabled when `autoTimeEnabled`; disable `Source` when `!autoTimeEnabled` and auto-close `isEditingNTP`; disable `Time zone city` when `autoTimeZoneEnabled`; format city picker with `"New York"` + `"UTC±X • IANA"`. |
| `ClockWorkApp` | `SearchablePickerView.swift` | Wrap `LazyVStack` in `ScrollViewReader` and `scrollTo(selectedID, anchor: .center)` on `onAppear`. |
| `raycast-scripts/` | `*.sh` (7 mutating + region) | Check `pgrep -x ClockWork >/dev/null || pgrep -x ClockWorkApp >/dev/null`; update `clockwork-set-region.sh` placeholder. |

---

## 4. Verification Strategy

### 4.1 Unit Tests (`Tests/ClockWorkCoreTests/`)
Keep the existing 5 tests (updating `allRegionsContainsExpected` for `"<Country> (<CODE>)"` `displayName`) and add three mock-backed suites using `ClockWorkEnvironment`, a mock `ShellRunning`, and an isolated `UserDefaults` suite:
1. **`ClockWorkService` Tests**: plist/file parsing, `autoTimeEnabled` fallback & persistence, atomic `setManualDate` / `setTimeZone` commands, `primaryDisplayLanguage`, and Country/Region `allRegions()`.
2. **`ClockWorkCLI` Tests**: 5-step `resolveRegionIdentifier` priority (`"US"` -> `"<lang>_US"`, `"fa_IR"` exact, `"United Kingdom"` exact, prefix/substring), `resolveTimeZoneIdentifier`, and `authorizationCancelled` handling.
3. **`ClockWorkViewModel` Tests**: state transitions (`manualDate` preservation when `!autoTimeEnabled`, quiet revert on `authorizationCancelled`, `isEditingNTP` auto-close) and `detailedDateTimeString` 12h/24h formatting across 24h-default locales (`en_GB`, `de_DE`).

### 4.2 Manual System-Level Verification Checklist
- [ ] **Unprivileged reads**: `clockwork status` and `clockwork status --json` succeed without sudo and match System Settings.
- [ ] **Unprivileged writes**: `clockwork 24h on|off|toggle` and `clockwork region US|GB|en_US|fa_IR` update preferences without an admin prompt.
- [ ] **Privileged writes**: `auto-time`, `ntp`, `datetime`, `auto-tz`, `timezone` prompt once for Touch ID / admin password; `datetime` and `timezone` auto-disable their respective auto-toggle in that same single prompt.
- [ ] **Cancelled authorization**: Cancelling the macOS admin prompt reverts the menu bar UI quietly (no error banner) and exits non-zero with `"Administrator authorization was cancelled."` in CLI/Raycast.
- [ ] **UI coupling**: Disabling `auto-time` disables `Source`, closes NTP editor, and enables manual `DatePicker` + `Apply`; disabling `auto-tz` enables the `Time zone city` picker; `timed` 1s follow-up refresh syncs state.
- [ ] **URL scheme & Raycast**: `open -g "clockwork://refresh"` refreshes state even before the popover has been opened; Raycast scripts detect running `ClockWork.app` (`ClockWork` or `ClockWorkApp`).

---

## 5. Build & Documentation Updates

- **`scripts/build-app.sh`**: No structural changes required (already packages `ClockWork.app` with `LSUIElement`, `clockwork://`, ad-hoc signing, and `--install`).
- **`README.md`**:
  - Update Menu Bar App description to note the icon-only menu bar item (`clock` icon) with the live-updating clock inside the popover.
  - Update `clockwork region` and `clockwork-set-region.sh` examples/descriptions to note support for region codes (`US`, `GB`), country names, and locale identifiers (`en_US`, `fa_IR`).
