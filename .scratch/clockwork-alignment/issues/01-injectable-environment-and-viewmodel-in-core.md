# 01: Extract injectable environment and move view model to core

**What to build:** Introduce injectable abstractions for shell execution, system file paths, shared preferences, and service operations, and move the menu bar view model into the core library so subsequent feature slices can be verified with fast, mock-backed unit tests while keeping all existing tests passing.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] Shell command execution, system paths, and shared `UserDefaults` (`com.clockwork.shared`) are injectable into the core service without changing production defaults
- [x] Core service exposes a protocol interface consumed by the CLI entry point and view model
- [x] The view model lives in the core library and is importable by the unit test target
- [x] All existing unit tests continue to pass
