---
tags: [building]
---

# Saving

Progress is saved every two minutes, when a player leaves and when a server closes. A lock stops two servers writing the same save.

- **Version 2** is the current save. Version 1 had four upgrades with five levels; those become [[Parts and stages|three stages]] on joining.
- [[Speedway]] times and medals are kept for the current week.
- Which maps are unlocked, and which one the player was on. Older saves start with only Pinebrook. See [[Manhaven]].
- [[Settings]] are saved too. Graphics is kept separately for touch screens and computers.
- The game is published, so treat every save as a real one. In Studio nothing is saved unless the published game is open and Studio is allowed to use saving. See [[Publishing]].

Code: `src/server/DataService.luau`.
