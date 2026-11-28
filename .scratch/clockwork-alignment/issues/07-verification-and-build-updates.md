# Plan Verification, Testing, and Build/Docs Updates

Type: grilling
Status: resolved
Blocked by: 06

## Question

Given the implementation plan in [Plan Implementation and Refactoring Across ClockWork](./06-implementation-and-refactoring-plan.md), what verification strategy and build/documentation updates are needed before execution?

Specifically:
- Which unit tests should be added to `Tests/ClockWorkCoreTests/` (e.g., CLI resolution/execution, plist/file parsing fallbacks, `autoTimeEnabled` fallback, `detailedDateTimeString` 12h/24h formatting, `ClockWorkViewModel` state transitions)?
- What manual/system-level verification checklist is needed for privileged writes (`systemsetup`, `com.apple.timezone.auto.plist`, `AppleLocale`, `AppleICUForce24HourTime`) and Raycast / `clockwork://refresh` flows?
- What updates are needed in `scripts/build-app.sh` and `README.md`?

## Answer

Verification strategy, testability refactor, and build/doc updates settled and added to [spec.md](../spec.md):

1. **`ClockWorkViewModel` Testability**: Move `ClockWorkViewModel` (which only depends on `Foundation`/`Observation`/`ClockWorkCore`, not `SwiftUI`) into `ClockWorkCore` so `ClockWorkCoreTests` can unit-test its state transitions and 12h/24h formatting directly with a mock `ClockWorkServiceProtocol`.
2. **Unit Tests (`Tests/ClockWorkCoreTests/`)**: Keep the existing 5 tests (updating `allRegionsContainsExpected` for the new `"<Country> (<CODE>)"` `displayName` format) and add three mock-backed test suites using `ClockWorkEnvironment`, a mock `ShellRunning`, and an isolated `UserDefaults` suite:
   - `ClockWorkService` plist/file parsing, `autoTimeEnabled` fallback & persistence, atomic `setManualDate` / `setTimeZone` commands, `primaryDisplayLanguage`, and Country/Region `allRegions()`.
   - `ClockWorkCLI` 5-step `resolveRegionIdentifier` priority (`"US"` -> `"<lang>_US"`, `"fa_IR"` exact, `"United Kingdom"` exact, prefix/substring), `resolveTimeZoneIdentifier`, and `authorizationCancelled` handling.
   - `ClockWorkViewModel` state transitions (`manualDate` preservation, quiet revert on `authorizationCancelled`, `isEditingNTP` auto-close) and `detailedDateTimeString` 12h/24h formatting across 24h-default locales (`en_GB`, `de_DE`).
3. **Manual System-Level Verification Checklist**: Added to [spec.md](../spec.md) covering unprivileged reads/writes (`status`, `24h`, `region`), privileged writes + cancelled admin prompt behavior, auto/manual coupling in UI & CLI, launch-time `clockwork://refresh`, and Raycast script execution.
4. **Build & Docs**: Leave `scripts/build-app.sh` unchanged; update `README.md` to document the icon-only menu bar item (live clock inside popover) and `clockwork region` / `clockwork-set-region.sh` accepting region codes (`US`, `GB`), country names, or locale identifiers (`en_US`, `fa_IR`).
