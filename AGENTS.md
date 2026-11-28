## Agent skills

### Issue tracker

Local markdown files under `.scratch/<feature>/`. See `docs/agents/issue-tracker.md`.

### Triage labels

Default triage labels (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context (`GLOSSARY.md` + `docs/adr/` at repo root). See `docs/agents/domain.md`.

## Codebase navigation

- **Core library (`ClockWorkCore`)**: `Sources/ClockWorkCore/` — models, `ClockWorkService`, `ClockWorkViewModel`, `ShellRunner`, `CLICommand`, `ClockWorkError`.
- **Menu bar app (`ClockWorkApp`)**: `Sources/ClockWorkApp/` — `ClockWorkApp.swift`, `PopoverContentView.swift`, `SearchablePickerView.swift`.
- **CLI (`clockwork`)**: `Sources/clockwork-cli/main.swift`.
- **Tests (`ClockWorkCoreTests`)**: `Tests/ClockWorkCoreTests/` (run with `swift test`).
- **Packaging**: `scripts/build-app.sh` (app bundle build); `scripts/setup-hooks.sh` (git hooks).
- **Raycast scripts**: `raycast-scripts/clockwork-*.sh`.
- **Code graph (`codebase-memory-mcp`)**: This repository is **not** indexed in `codebase-memory-mcp`; locate files directly using the paths above instead of running `list_projects` or graph queries.
