# 01: Initialize Git repository and pre-commit guardrails

**What to build:** Initialize a Git repository in ClockWork with a `.gitignore` covering build outputs, packaged app artifacts, and macOS metadata, create an initial baseline commit, and install a versioned pre-commit hook (plus setup mechanism) that blocks commits if `swift build`, `swift test`, or `bash -n` on the Raycast scripts fails.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Git repository is initialized with an initial baseline commit and clean `git status`
- [ ] `.gitignore` excludes SwiftPM build artifacts, packaged `.app` output, and `.DS_Store` (while keeping `.scratch/` or intentional project files as appropriate)
- [ ] A pre-commit hook runs `swift build`, `swift test`, and `bash -n` across the Raycast scripts and aborts the commit on any failure
- [ ] Hook installation is reproducible from the repo (e.g., via `core.hooksPath` or a setup script)
