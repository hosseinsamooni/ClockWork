# 07: Wire launch-time URL refresh and Raycast app process detection

**What to build:** Register the `clockwork://refresh` URL handler at app launch rather than inside the lazy popover so refreshes work before the popover is ever opened, and update mutating Raycast scripts to detect either `ClockWork` or `ClockWorkApp` before triggering a refresh.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] `clockwork://refresh` URL handling is wired during app launch lifecycle rather than waiting for the popover view to appear
- [x] Mutating Raycast scripts check for both `ClockWork` and `ClockWorkApp` process names before invoking `open -g "clockwork://refresh"`

## Comments

Implemented launch-time URL handler wiring in `Sources/ClockWorkApp/ClockWorkApp.swift` (with `AppDelegate.pendingURLs` buffering and `MenuBarExtra` label `onAppear`/`onOpenURL`) and updated all 7 mutating scripts in `raycast-scripts/` to check `ClockWork` or `ClockWorkApp`.
