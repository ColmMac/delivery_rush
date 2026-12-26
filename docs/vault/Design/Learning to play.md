---
tags: [design]
---

# Learning to play

There are no lesson screens. The game watches what you are doing and shows at most one short prompt, like "Make it faster!", with a ring around the button.

- A prompt goes away once you have done the thing.
- The menu starts small. Garage and Map come after the first delivery, Rewards after two, the rest after three.
- **The garage is taught after the first delivery.** The results have no Buy button until a first part has been fitted, only **Go to the garage**. In there the prompts point at Performance, then Buy, then the way out. From then on the results sell parts too.

![[first-delivery.jpg|700]]

- **Daily goals** are taught after the third delivery: open Goals, look at the first one, and later collect the first prize.
- **Nitro takedowns** are taught at the start of the first race, by a plate with a bar that fills while the nitro is held. It never takes over the controls, and once read or done it stays away.
- The first jobs are short and have twice the time.
- A handful of short words each. Keys are shown as pictures, or as controller buttons for whoever holds one. See [[Controls#The right button for the right device]].

Code: `src/shared/TutorialConfig.luau` (what to say and when), `src/client/UI/Coach.luau` (showing it).
