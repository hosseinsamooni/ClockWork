# ClockWork Alignment Map

## Destination

An audited, aligned specification and implementation plan for `ClockWork` (`ClockWorkCore`, `ClockWorkApp`, `clockwork-cli`, and `raycast-scripts/`) that accurately controls all 7 macOS Date & Time settings from the reference screenshot plus System Region, using Raycast Script Commands and standard macOS admin authorization.

## Notes

- **Skills to consult**: `grilling`, `domain-modeling` (and `research` for `research` tickets).
- **Issue tracker**: Local markdown under `.scratch/clockwork-alignment/`.
- **In-scope settings**:
  1. Set time and date automatically
  2. Source (NTP server)
  3. Date and time (manual)
  4. 24-hour time
  5. Set time zone automatically using your current location
  6. Time zone (readout)
  7. Time zone city (picker)
  8. System Region (locale / country)

## Decisions so far

<!-- One line per resolved ticket: - [<closed ticket title>](link): <one-line gist of the answer> -->
- [Verify macOS Date, Time, Time Zone, and Region Read/Write APIs](./issues/01-verify-macos-read-write-apis.md): `/private/var/db/timed/com.apple.timed.plist` is unreadable without root (`_timed:_timed`), causing `autoTimeEnabled` to fall back to `true`; `systemsetup` requires admin even for reads, while `/etc/ntp.conf`, `/Library/Preferences/com.apple.timezone.auto.plist`, `/etc/localtime`, and `AppleLocale`/`AppleICUForce24HourTime` are readable/writable as expected.
- [Audit Existing ClockWork Codebase and Tests](./issues/02-audit-existing-cli-and-app-gaps.md): All 5 `ClockWorkCore` tests pass, and all 8 controls exist, but gaps remain in disabled-state coupling, `autoTimeEnabled` fallback, 12h/region formatting, region matching (`"US"` -> `"Australia"`), and `clockwork://refresh` before first popover open.
- [Design System Region Model and Picker](./issues/03-region-model-and-picker-design.md): UI picker lists Countries/Regions paired with the user's primary Display Language (`<lang>_<REGION>`); CLI/Raycast accept both region codes/names and full Locale Identifiers with exact-match priority; `GLOSSARY.md` created.
- [Define Auto vs. Manual Coupling and Authorization UX](./issues/04-auto-vs-manual-coupling-and-error-ux.md): Menu bar mirrors System Settings (all rows visible; Source enabled only when auto-time is on; manual Date & Time and Time zone city enabled only when their auto-toggle is off); CLI/Raycast auto-disable conflicting auto-toggles in one admin prompt; cancelled auth reverts quietly in UI; 1s follow-up `refresh()` + persisted `autoTimeEnabled` fallback.
- [Decide Menu Bar Appearance and Raycast UX Polish](./issues/05-menubar-and-raycast-ux-polish.md): Menu bar item is icon-only (`clock` SF Symbol); city picker shows `"New York"` + `"UTC-5 • America/New_York"` and auto-scrolls to `selectedID`; `onOpenURL` wired in `AppDelegate` at launch; Raycast scripts check `ClockWork` or `ClockWorkApp` and update region placeholder.
- [Plan Implementation and Refactoring Across ClockWork](./issues/06-implementation-and-refactoring-plan.md): Published consolidated [spec.md](./spec.md) and file-by-file plan adding `ShellRunning`/`ClockWorkServiceProtocol`/`ClockWorkEnvironment` seams, shared `com.clockwork.shared` `UserDefaults` fallback, Country/Region `RegionOption` model, 5-step CLI region resolution, `DatePicker`/NTP/city disabled-state coupling, `ScrollViewReader` auto-scroll, launch-time `onOpenURL`, and `ClockWorkApp` Raycast process detection.
- [Plan Verification, Testing, and Build/Docs Updates](./issues/07-verification-and-build-updates.md): Move `ClockWorkViewModel` to `ClockWorkCore` for unit testing; add mock-backed `ClockWorkService`, `ClockWorkCLI`, and `ClockWorkViewModel` test suites; add manual system-level verification checklist to [spec.md](./spec.md); keep `scripts/build-app.sh` unchanged and update `README.md` for icon-only menu bar and region inputs.

## Not yet specified

<!-- All initial design fog has graduated to tickets 06 and 07. -->

## Out of scope

- Rebuilding `ClockWork` from scratch (evolving the existing codebase instead).
- Full TypeScript/Node Raycast Extension (sticking with Raycast Script Commands).
- Background privileged helper daemon or passwordless `sudoers` (using standard macOS admin authorization prompts).
- Other Language & Region sub-settings (temperature unit, measurement system, first day of week, custom number/date formats).
- Multi-setting Raycast presets/profiles (keeping the 8 focused 1-to-1 scripts).
