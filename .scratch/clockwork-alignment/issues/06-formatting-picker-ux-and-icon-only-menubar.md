# 06: Fix 12h/24h formatting, picker UX, and icon-only menu bar label

**What to build:** Enforce 12-hour vs 24-hour formatting in the detailed clock readout even in 24-hour-default locales, simplify time zone city picker rows to show city name and dynamic UTC offset with IANA identifier, scroll searchable pickers to the active selection on open, switch the menu bar item to icon-only, and update the README menu bar description.

**Blocked by:** 01: Extract injectable environment and move view model to core

**Status:** resolved

- [x] Detailed date/time readout renders 12-hour format with AM/PM when 24-hour time is off, even under 24h-default **Locale Identifiers** (`en_GB`, `de_DE`), and 24-hour format when 24-hour time is on
- [x] Time zone city picker rows display `"<City>"` as the title (without redundant continent suffix) and `"UTC±X • <IANA>"` as the subtitle using the current date's offset
- [x] Searchable picker scrolls automatically to the currently selected item on appear
- [x] Menu bar extra displays only the clock icon (no live clock text in the menu bar)
- [x] `README.md` reflects the icon-only menu bar item and live clock inside the popover
- [x] Unit tests verify 12-hour and 24-hour formatting across 24h-default **Locale Identifiers**
