# Design System Region Model and Picker

Type: grilling
Status: resolved
Blocked by: 01

## Question

Based on the macOS locale findings from [Verify macOS Date, Time, Time Zone, and Region Read/Write APIs](./01-verify-macos-read-write-apis.md), how should System Region be modeled and presented in `ClockWork`?

Specifically:
- How should the UI picker list Country/Region options while preserving the user's primary language (e.g., `en_GB`, `en_DE`, `en_JP` vs. `AppleLocale` `@rg=` overrides)?
- Should the CLI (`clockwork region`) and Raycast script accept both country/region names/codes and explicit full locale identifiers?
- What domain terms should be recorded in `GLOSSARY.md` (e.g., *System Region* vs. *Locale*)?

## Answer

1. **UI Picker & Language Preservation:**
   - Present a clean **Country / Region** picker (ISO region codes + localized country names, e.g., `United Kingdom (GB)`), removing the current `Locale.availableIdentifiers` cartesian list and double-parentheses formatting (`"English (United States) (en_US)"`).
   - Selecting a region constructs `<primaryLanguage>_<REGION>` (e.g., `en_GB`, `en_DE`) using the user's current primary **Display Language** from `AppleLocale` / `AppleLanguages` (while still reading and displaying any custom `AppleLocale` already set on the system).
2. **CLI & Raycast Input Matching:**
   - `clockwork region <query>` and `raycast-scripts/clockwork-set-region.sh` accept both country/region inputs (`US`, `GB`, `United Kingdom`) and explicit full **Locale Identifiers** (`en_US`, `fa_IR`).
   - Resolution order:
     1. Exact full **Locale Identifier** match (e.g., `en_US`)
     2. Exact ISO country/region code match (e.g., `US` → `<primaryLanguage>_US`)
     3. Exact country/region display name match (e.g., `United States`)
     4. Prefix match, then substring match (fixing the `"US"` → `"Australia"` bug).
3. **Domain Terminology:**
   - Created [GLOSSARY.md](../../../GLOSSARY.md) at the repo root defining **System Region**, **Display Language**, and **Locale Identifier**.
