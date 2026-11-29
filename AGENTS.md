## Agent skills

### Issue tracker

Local markdown files under `.scratch/<feature>/`. See `docs/agents/issue-tracker.md`.

### Triage labels

Default triage labels (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context (`GLOSSARY.md` + `docs/adr/` at repo root). See `docs/agents/domain.md`.

## Codebase navigation

- **Core library (`ClockWorkCore`)**: `Sources/ClockWorkCore/` — models, `ClockWorkService`, `ClockWorkViewModel`, `ShellRunner`, `CLICommand`, `ClockWorkError`.
- **Menu bar app (`ClockWorkApp`)**: `Sources/ClockWorkApp/` — `ClockWorkApp.swift`, `PopoverContentView.swift`, `SearchablePickerView.swift`, `RegionTheme.swift`, `LiquidGlass.swift`.
- **CLI (`clockwork`)**: `Sources/clockwork-cli/main.swift`.
- **Tests (`ClockWorkCoreTests`)**: `Tests/ClockWorkCoreTests/` (run with `swift test`).
- **Packaging**: `scripts/build-app.sh` (builds release `dist/ClockWork.app`; pass `--install` to install to `/Applications` or `~/Applications` and symlink `clockwork` to `~/.local/bin/clockwork`); `scripts/setup-hooks.sh` (git hooks).
- **Raycast scripts**: `raycast-scripts/clockwork-*.sh`.
- **Code graph (`codebase-memory-mcp`)**: This repository is **not** indexed in `codebase-memory-mcp`; locate files directly using the paths above instead of running `list_projects` or graph queries.

## Build & packaging convention

- `swift build` only compiles debug binaries under `.build/debug/`; it does **not** update `dist/ClockWork.app`.
- After making changes to `ClockWorkApp` or `clockwork-cli` that the user will run as a macOS app, run `./scripts/build-app.sh` (or `./scripts/build-app.sh --install` if updating the installed app) and report `dist/ClockWork.app` as the built app bundle.
