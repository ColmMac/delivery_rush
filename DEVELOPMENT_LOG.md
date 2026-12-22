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

## Phase 3: The city

- New landmark library (`tools/assets/landmarks.py`): hospital, cinema, petrol station, school, fire station, library, Ferris wheel, lighthouse, tower crane and a half-built office. They fill plots that were empty, so the map is the same size.
- Shops: some now have flats above them. The yards behind them are market squares or car parks with bins, food trucks and stalls.
- Roads: traffic lights at the ten busiest junctions, stop lines, denser zebra crossings, and centre lines that stop short of crossings. Street-name signs at corners.
- Two new stop kinds, Medical and Civic, give 106 delivery stops in place of 98.
- Saved parts on containers, fences, lamps and pines. The city is 20,418 parts, up 5% from 19,369.
- Checked: lint, 121 tests, Blender renders. The traffic lights are static until Phase 8.
- Not checked: frame rate and streaming on a real device.
