# 02: Add macOS CI workflow with app-bundle smoke check

**What to build:** Add a GitHub Actions workflow running on macOS that builds the Swift targets, runs the full test suite, validates Raycast shell script syntax with `bash -n`, and runs the app packaging script without installing to verify `ClockWork.app` and its `Info.plist` URL scheme assembly on every push and pull request.

**Blocked by:** 01 (Initialize Git repository and pre-commit guardrails)

**Status:** ready-for-agent

- [ ] A macOS CI workflow triggers on push and pull requests
- [ ] CI runs `swift build` and `swift test` and fails on any build or test error
- [ ] CI runs `bash -n` on all Raycast scripts
- [ ] CI runs the packaging script (non-install mode) and verifies the assembled `.app` bundle and `Info.plist` exist
