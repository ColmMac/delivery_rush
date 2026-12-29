---
tags: [design]
---

# Controls

| Action | Keyboard | Gamepad | Touch |
|---|---|---|---|
| Drive, brake and reverse | W / S | RT / LT | GAS / BRAKE |
| Steer | A / D | Left stick | The wheel, anywhere in the slot at the bottom left |
| Drift | Space, or hold A / D | X, or hold the stick over | Slide the thumb on past the glowing end of the slot |
| Nitro | Shift | A | NITRO, which is gas as well |
| [[Driving#Nitro takedowns\|Takedown]] | Hold Shift for 1.5 seconds, then hit a car | Hold A | Hold NITRO |
| Horn | F | Press the left stick | Horn |
| Reset the car | R | D-pad down | Reset |
| Job list | N or Q | Y | Choose a job, or the track at the top |
| Leaf through a window, close it | | LB / RB, B | Tap |
| Garage | G | D-pad right | Garage |
| Goals and progress, rewards, depot, shop | J, B, H, K | | Buttons at the top |
| Maps | M | Back | Map |
| [[Settings]] | P | D-pad left | The cog at the top |
| Starter Pack, while its badge shows | U | | Tap the badge |
| Road map | Click the small map | | Tap the small map |
| Time trial, on the [[Speedway]] line | T | D-pad up | Time trial |
| Join or decline a [[Speedway#The race|race]] | Y / X | RB / LB | Join / Decline |

The Controls page in [[Settings]] shows this to players, for the device they are holding. Change it there too: `KEYS` in `SettingsScreen.luau`.

**In a menu on a controller** one button is always chosen (`UI/Focus`): the left stick or the D-pad moves, A presses, B closes. LB and RB leaf through the pages.

## The right button for the right device

Everything that says "press this" follows what the player is holding, and changes the moment they pick up something else: keys on a keyboard, the buttons of an Xbox or PlayStation controller, nothing on a touch screen, where buttons say what they do. `src/client/UI/Prompts.luau` holds the one table of which controller button does the same as which key (`PAD`). A new key that has a controller button goes in there and nowhere else.

## On a phone

- **Left thumb: one steering slot.** Where the thumb lands is where the wheel is, at once. Two thirds of the way out is full lock, and beyond that the ends glow and the tail swings out, further the further it goes. There is no drift button.
- **Right thumb: gas, brake, nitro.** The thumb can roll from one to the next without letting go. Nitro is gas as well, because one thumb cannot hold two.
- Everything keeps clear of the notch and rounded corners. A controller that is plugged in takes the touch buttons away.

`EDGE`, `SLOT`, `REACH`, `REST`, `FIRST` and `LOCK` at the top of `src/client/UI/Controls.luau` set the size and feel.

**There is no getting out of the car.** You join, respawn and travel sitting in it. If a glitch ever throws you out, Reset puts you back, even if the car is gone or on the other side of the map.

## In the garage

| Key | |
|---|---|
| 1 to 4 | Open a page |
| Q / E | Change tab |
| Arrows | Choose |
| Z / X, or drag | Turn the car |
| Enter | Buy or fit |
| Backspace | Back |
| G | Close |
