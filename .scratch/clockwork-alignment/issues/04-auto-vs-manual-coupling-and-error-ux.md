# Define Auto vs. Manual Coupling and Authorization UX

Type: grilling
Status: resolved
Blocked by: 01, 02

## Question

Based on [Verify macOS Date, Time, Time Zone, and Region Read/Write APIs](./01-verify-macos-read-write-apis.md) and [Audit Existing ClockWork Codebase and Tests](./02-audit-existing-cli-and-app-gaps.md), how should automatic toggles couple with manual controls and authorization prompts?

Specifically:
- In the menu bar UI: should manual Date & Time and Time Zone City be disabled when their respective auto-toggles are on, or should picking one prompt/auto-disable?
- In the CLI / Raycast: should `clockwork datetime` and `clockwork timezone` automatically disable `auto-time` / `auto-tz` first (combining into one admin prompt if possible), or fail with a clear message?
- How should cancelled Touch ID / password prompts and `timed` sync delays be surfaced in the UI and Raycast?

## Answer

1. **Menu bar UI disabled-state coupling:** Mirror macOS System Settings by keeping all rows visible and coupling disabled states to their auto-toggles:
   - **Source (NTP server):** enabled only when `autoTimeEnabled == true`.
   - **Date and time (manual):** always visible; enabled only when `autoTimeEnabled == false`, and `refresh()` must not overwrite `manualDate` while `autoTimeEnabled == false` or while the user is editing.
   - **Time zone city (picker):** enabled only when `autoTimeZoneEnabled == false`.
2. **CLI & Raycast auto-disable:** `setManualDate` and `setTimeZone` automatically disable their conflicting auto-toggle (`systemsetup -setusingnetworktime off` / `defaults write /Library/Preferences/com.apple.timezone.auto Active -bool NO && (killall -HUP timed 2>/dev/null || true)`) in the **same** single `osascript` admin prompt before applying the manual change.
3. **Cancelled Touch ID / password prompt UX:**
   - **Menu bar app:** Treat `ClockWorkError.authorizationCancelled` as a quiet cancellation—revert to the actual system state without showing a persistent red error banner (reserving the error banner for real failures).
   - **CLI / Raycast:** Exit non-zero with `"Administrator authorization was cancelled."`.
4. **`timed` sync & state-readout lag:** After privileged writes in `ClockWorkViewModel`, trigger an immediate `refresh()` plus a single delayed follow-up `refresh()` (~1 second) to catch `timed` updates; keep CLI and Raycast synchronous without polling.
5. **`autoTimeEnabled` fallback persistence:** When `/private/var/db/timed/com.apple.timed.plist` is unreadable without root, fall back to a ClockWork-persisted last-known `autoTimeEnabled` state (updated whenever ClockWork sets `autoTimeEnabled` or auto-disables it via `setManualDate`, defaulting to `true` only if never recorded).
