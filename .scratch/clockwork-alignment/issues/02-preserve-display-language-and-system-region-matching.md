# 02: Preserve Display Language and unify System Region matching

**What to build:** Keep the user's primary **Display Language** intact when listing or selecting a **System Region** (writing `<primaryLanguage>_<REGION>` as the **Locale Identifier**), format read state using the active **Locale Identifier**, support 5-step priority matching in the CLI for both region codes/names and explicit **Locale Identifiers**, and update the Raycast region script placeholder and documentation examples.

**Blocked by:** 01: Extract injectable environment and move view model to core

**Status:** resolved

- [x] Primary **Display Language** is resolved from `AppleLocale` or `AppleLanguages` (falling back to `"en"`) and preserved when selecting a **System Region**
- [x] Available **System Region** options list countries/territories formatted as `"<Localized Country> (<CODE>)"` paired with the primary **Display Language**
- [x] State readout formats date/time strings using the active **Locale Identifier**
- [x] CLI region resolution follows the 5-step priority order: exact **Locale Identifier**, exact ISO region code, exact country/region display name, prefix match, and substring match
- [x] Raycast region script placeholder and `README.md` examples reflect support for region codes, country names, and **Locale Identifiers**
- [x] Unit tests cover primary **Display Language** resolution, **System Region** listing, and all 5 CLI matching steps
