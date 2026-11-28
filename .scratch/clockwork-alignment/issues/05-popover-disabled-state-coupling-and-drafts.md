# 05: Enforce System Settings disabled-state coupling and draft preservation in popover

**What to build:** Mirror macOS System Settings in the menu bar popover by keeping all 8 controls visible while enforcing their disabled-state coupling: disabling `Source` (and auto-closing the NTP editor) when automatic time is off, keeping manual date/time controls always visible and enabled only when automatic time is off (preserving in-progress drafts across refreshes), and disabling the time zone city picker when automatic time zone is on.

**Blocked by:** 01: Extract injectable environment and move view model to core

**Status:** resolved

- [x] `Source` control is enabled only when automatic time is on and no write is applying; disabling automatic time automatically closes the NTP editor
- [x] Manual `DatePicker` and `Apply` remain visible at all times and are enabled only when automatic time is off and no write is applying
- [x] View model refreshes only overwrite `manualDate` with current time when automatic time is on, on `true -> false` transitions, or after a successful manual date write
- [x] Time zone city picker button is enabled only when automatic time zone is off and no write is applying
- [x] Unit tests verify `manualDate` draft preservation and NTP editor auto-close transitions
