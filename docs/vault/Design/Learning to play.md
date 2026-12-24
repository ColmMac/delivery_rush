---
tags: [design]
---

# Learning to play

There are no lesson screens. The game watches what you are doing and shows at most one short prompt, like "Make it faster!", with a ring around the button.

- A prompt goes away once you have done the thing.
- The menu starts small. Garage and Map come after the first delivery, Rewards after two, the rest after three.
- **Daily goals** are taught after the third delivery: open Goals, look at the first one, and later collect the first prize.
- The first jobs are short and have twice the time.
- A handful of short words each. Keys are shown as pictures.

Code: `src/shared/TutorialConfig.luau` (what to say and when), `src/client/UI/Coach.luau` (showing it).
