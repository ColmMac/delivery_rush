---
tags: [building]
---

# Saving

Progress is saved every two minutes, when a player leaves and when a server closes. A lock stops two servers writing the same save.

- **Version 2** is the current save. Version 1 had four upgrades with five levels; those become [[Parts and stages|three stages]] on joining.
- [[Speedway]] times and medals are kept for the current week.
- In Studio nothing is saved until the place is published and Studio is allowed to use saving. See [[Publishing]].

Code: `src/server/DataService.luau`.
