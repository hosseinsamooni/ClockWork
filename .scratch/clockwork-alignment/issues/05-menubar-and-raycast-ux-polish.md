# Decide Menu Bar Appearance and Raycast UX Polish

Type: grilling
Status: resolved
Blocked by: 02

## Question

Based on [Audit Existing ClockWork Codebase and Tests](./02-audit-existing-cli-and-app-gaps.md), what exact UX polish should be specified for the menu bar item and Raycast Script Commands?

Specifically:
- Menu bar item: icon + live clock, icon-only, or user-toggleable? Should it show seconds or follow 24h/locale formatting?
- Raycast Script Commands: are any argument types, fuzzy matching, output modes, or `clockwork://refresh` triggers missing? Should quick presets/profiles be deferred or included?

## Answer

1. **Menu Bar Item Appearance:**
   - Display **icon-only** (`Image(systemName: "clock")`) in the menu bar, without the live clock text (`menuBarTimeString`).
   - Keep `menuBarTimeString` / `detailedDateTimeString` logic accurate inside the popover and view model, and keep `clockwork://refresh` syncing the view model state.

2. **Picker Row Formatting & Auto-Scroll:**
   - Format Time Zone City rows with title **`New York`** (no redundant continent prefix) and subtitle **`UTC-5 • America/New_York`** (or current offset).
   - Update `SearchablePickerView` to automatically scroll to `selectedID` when opened.

3. **Raycast `clockwork://refresh` & Process Detection:**
   - Wire `AppDelegate.onOpenURL` at app launch (not inside the lazy `MenuBarExtra` popover content) so `clockwork://refresh` works even before the popover is first opened.
   - Update all mutating `raycast-scripts/*.sh` to check both `pgrep -x ClockWork` and `pgrep -x ClockWorkApp` so dev runs via `swift run` also receive `clockwork://refresh`.

4. **Raycast Script Scope & Placeholders:**
   - Keep the existing 8 focused scripts (1 `fullOutput` status script + 7 `compact` mutating scripts).
   - Update `raycast-scripts/clockwork-set-region.sh` placeholder to `"e.g. GB, United Kingdom, or en_GB"` to match the System Region design.
   - Multi-setting Raycast presets/profiles are out of scope for this effort.
