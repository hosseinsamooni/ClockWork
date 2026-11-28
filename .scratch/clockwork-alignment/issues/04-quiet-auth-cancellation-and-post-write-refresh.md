# 04: Handle cancelled authorization quietly and add post-write refresh

**What to build:** Treat cancelled macOS administrator authorization quietly in the menu bar app (reverting to actual system state without showing an error banner) while keeping non-zero error reporting in CLI and Raycast, add a ~1s delayed follow-up refresh after privileged writes to catch `timed` daemon updates, and refresh picker lists when the **System Region** changes.

**Blocked by:** 01: Extract injectable environment and move view model to core

**Status:** resolved

- [x] Cancelling administrator authorization in the view model refreshes/reverts to actual system state without populating `errorMessage`
- [x] Real errors (invalid arguments or failed commands) still populate `errorMessage` in the view model
- [x] CLI exits non-zero with `"Administrator authorization was cancelled."` when authorization is cancelled
- [x] Privileged writes in the view model trigger an immediate refresh plus a single ~1s delayed follow-up refresh
- [x] Changing **System Region** refreshes the time zone cities and **System Region** option lists
- [x] Unit tests cover quiet cancellation, error propagation, and CLI cancellation exit behavior
