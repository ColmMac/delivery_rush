# Development log

Overnight session. Newest phase last. Test counts come from `tools/check.sh`.

## Phase 1: Understand the project

- Read all source, tools and tests. Findings are in `OVERNIGHT_AUDIT.md`.
- Baseline: 117 of 117 tests pass, lint is clean, formatting check fails.
- Rebuilt the town data with the existing scripts and got identical files, so the generators are safe to extend.

## Phase 2: Code quality and security

- Saves: a write now succeeds only while this server holds the lock, and reports honestly when it did not. Fixes purchases being confirmed without a save, and late retries re-locking a released profile. Autosaves are spread out.
- Gamepasses: ownership is confirmed with Roblox instead of trusting the client-raised event.
- Teleport check for cars (`VehicleService.movedFairly`), now required to collect supply crates.
- Raids end without a bonus when there is no car to chase.
- Changing car retries seating for a second instead of relying on one attempt.
- Route finding is precomputed: each distance is now a table lookup instead of a full search.
- Tests: 121, all passing. New ones cover each fix above except seating, which needs real Roblox.
