# 03: Persist automatic time fallback and atomically disable auto-toggles on manual overrides

**What to build:** Persist the last-known automatic time setting in the shared preferences domain as a fallback when the root-only system plist is unreadable, and update manual date/time and time zone commands so they automatically disable their respective auto-toggles in the same single administrator prompt.

**Blocked by:** 01: Extract injectable environment and move view model to core

**Status:** resolved

- [x] Setting automatic time or setting a manual date/time persists the resulting `autoTimeEnabled` state in the shared `UserDefaults` domain
- [x] Reading automatic time falls back to the persisted shared preference when `com.apple.timed.plist` is unreadable, defaulting to `true` only if never recorded
- [x] Setting a manual date/time disables automatic network time and sets the date/time in a single administrator authorization prompt
- [x] Setting a manual time zone disables automatic time zone, signals `timed`, and sets the time zone in a single administrator authorization prompt
- [x] Unit tests verify fallback persistence and the generated atomic shell commands
