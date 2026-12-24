---
tags: [design]
---

# Settings

Open with the small cog at the top of the screen, **P**, or D-pad left. The key is shown next to the cog, and changes to the controller button when one is in use. Touch screens show only the cog. Changes work at once and are saved with the player.

> [!warning] Not tested yet
> Written while another job was using the project. See [[To do]].

| Page | Setting | Choices |
|---|---|---|
| Graphics | Graphics | Auto, Low, Medium, High |
| | Show frame rate | On, Off |
| Sound | Volume | 0 to 100, for everything |
| | Music, Cars and town, Menus and rewards | 0 to 100 each |
| Game | Camera distance | Close, Normal, Far |
| | Camera shake | On, Off |
| | Speed | MPH, KM/H |
| | Reset settings | |
| Controls | The buttons for keyboard, controller or touch, whichever is in use | |

## Look

The same as the rest of the menus ([[Interface]]): cut panels with an orange rim, a coloured picture and a heavy title on every row, yellow for the open tab, orange for what is chosen. The slider handle is the white dot from the delivery track.

The cog is an open white outline with a dark edge, from a picture the user gave. It is drawn by code, so nothing has to be uploaded.

## What graphics changes

| | High | Medium | Low |
|---|---|---|---|
| Shadows | Yes | No | No |
| Street lamps that light the road | All | Half | A quarter |
| Rain and snow | Full | Half | A quarter |
| Traffic | Full | Full | About half |
| Clouds, glow and sun rays | Yes | Yes | No |

**Auto** starts at High and steps down if the game stays slow. It never steps back up by itself.

Roblox does not let a game change its own Graphics Quality slider, so the page points to it.

## Where to change it

- `src/shared/SettingsConfig.luau`: the list of settings and what they start as
- `src/client/UI/SettingsScreen.luau`: the pages
- `src/client/UI/Cog.luau`: the cog
- `src/client/World/Quality.luau`: graphics levels
