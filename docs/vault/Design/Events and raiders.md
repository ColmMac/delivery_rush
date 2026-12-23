---
tags: [design]
---

# Events and raiders

Something happens in town every few minutes.

| Event | For everyone in the server |
|---|---|
| Rush hour | Every delivery pays 50% more |
| Surge pricing | One kind of pickup pays double |
| Downpour | Slippery roads, 30% better pay |
| Supply drop | Five crates to find, marked on the [[Map]] |
| Big order | Fill one bar together, and everybody who helped is paid |

## Raiders

They chase you for the parcel. Stay away for 42 seconds, or drive well enough that they cannot stay alongside.

- Escaping adds 25% to the pay. Being caught costs 40%, never the whole parcel.
- They start at level 3. The first chase is slower and gentler.

Code: `src/shared/EventConfig.luau`, `src/server/EventService.luau`, `RaidService.luau`, `RaiderBrain.luau`.
