---
tags: [design]
---

# Learning to play

There are no lesson screens. The game watches what you are doing and shows at most one short prompt, like "Make it faster!", with a ring around the button.

- A prompt goes away once you have done the thing.
- The menu starts small. Jobs and Garage come after the first delivery, Rewards after two, the rest after three.
- The first jobs are short and have twice the time.
- A handful of short words each. Keys are shown as pictures.

Code: `src/shared/TutorialConfig.luau` (what to say and when), `src/client/UI/Coach.luau` (showing it).
