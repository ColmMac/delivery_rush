---
tags: [design]
---

# Interface

One look for every screen, taken from the reference pictures.

- **Dark glass panels** with a hairline edge and small round corners. No thick outlines, except on words straight over the town.
- **White** words and flat icons, **grey** for the small print.
- **Amber** for what is chosen and what to press next, **green** for accepting, buying and money, **red** only for danger.
- Builder Sans everywhere, in sentence case.
- Every button shows its key on a computer. See [[Controls]].
- Colourful pictures only for things you deliver, win or drive.

## On the road

On a computer everything you own is one column on the left: menu, cash and Shop, level, goal, town event, small map. It closes up when something is hidden, and in a short window the small map gives up height first. On a phone the same panels sit along the top, clear of the thumbs.

Prompts ring one button, with one arrow beside it, never two. See [[Learning to play]].

## Where to change it

`src/client/UI/Kit.luau` holds the colours, panels, buttons, key hints, windows and the column (`Kit.dock`).
