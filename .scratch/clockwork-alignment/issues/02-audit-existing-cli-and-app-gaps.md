# Audit Existing ClockWork Codebase and Tests

Type: research
Status: resolved

## Question

Where does the current implementation across `Sources/ClockWorkCore/`, `Sources/ClockWorkApp/`, `Sources/clockwork-cli/`, `raycast-scripts/`, and `Tests/` diverge from the 7 Date & Time controls in the screenshot + System Region?

Specifically:
1. Run `swift test` and check what is currently tested and passing.
2. Inventory every control in `PopoverContentView.swift`, `ClockWorkViewModel.swift`, `ClockWorkApp.swift`, `CLICommand.swift`, and `raycast-scripts/*.sh` against the 8 target settings.
3. Identify any obvious bugs, missing states, or inconsistencies (e.g., disabled states, `clockwork://refresh` syncing, error handling, picker formatting).

## Answer

Audit completed and documented in [02-existing-codebase-audit.md](../research/02-existing-codebase-audit.md).

Key findings:
- **Tests (`swift test`):** 5/5 tests in `ClockWorkCore Tests` pass (`0.026s`), covering `readState`, `allTimeZoneCities`, `allRegions`, escaping helpers, and `ClockWorkCLI.parse`. No tests exist for `ClockWorkCLI.run`, `ClockWorkService` writes/fallbacks, `ClockWorkViewModel`, or `ClockWorkError`.
- **Control coverage:** All 8 target controls (7 Date & Time controls + System Region) exist across `PopoverContentView.swift`, `ClockWorkViewModel.swift`, `ClockWorkService.swift`, `CLICommand.swift`, and `raycast-scripts/*.sh`.
- **Top bugs & gaps:**
  1. `Time zone city` button (`PopoverContentView.swift:356`) is not disabled when `autoTimeZoneEnabled` is `true`; `Source` (`:195`) is not disabled when `autoTimeEnabled` is `false`; manual `DatePicker` is hidden when `autoTimeEnabled` is `true` and `refresh()` clobbers `manualDate` (`ClockWorkViewModel.swift:79`).
  2. `readAutoTimeAndNTPServer()` has a dead ternary (`hasNtpServer ? true : true` at `ClockWorkService.swift:297`), always reporting `autoTimeEnabled = true` on fallback.
  3. `detailedDateTimeString` (`ClockWorkViewModel.swift:43-53`) does not enforce 12-hour format when `is24HourTime == false` in 24h-default locales.
  4. `resolveRegionIdentifier` (`CLICommand.swift:178-188`) substring-matches `"US"` against `"Australia"` before `"en_US"`; `allRegions()` (`ClockWorkService.swift:183`) formats `displayName` with double parentheses (`"English (United States) (en_US)"`).
  5. `clockwork://refresh` (`ClockWorkApp.swift:27-34`) is wired inside `PopoverContentView`, so URL events arriving before the popover is first opened are dropped (leaving the menu bar label stale).
