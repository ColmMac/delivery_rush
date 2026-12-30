---
tags: [project]
---

# Publishing

**Published on 30 December 2026** as [Deliver or Get Robbed!](https://www.roblox.com/games/81650256826768), owned by the group, over the page made there on 26 December. Its settings and numbers are on the [Creator Hub](https://create.roblox.com/dashboard/creations/experiences/10795131510/overview).

To send a new version: run `tools/check.sh`, which also rebuilds the game file, open `build/DeliveryRush.rbxl` in Studio, and use **File > Publish to Roblox As** over that same game. The passes, products and uploads belong to it, so never make a new one. Servers that are already running keep the old version until they are restarted.

The step-by-step list is `docs/STUDIO_SESSION.md` in the project. In short:

- [x] Publish to Roblox under the **group**. The sounds belong to the group and are not allowed in a game owned by anyone else
- [ ] Check on the Creator Hub who can play it. Keep it private until the boxes here are ticked
- [ ] Experience Settings > Security: turn on **Allow Mesh / Image APIs**. Without it, anything not uploaded shows as plain blocks, and **wraps never show**, uploaded or not
- [ ] Game Settings > Security: turn on **Studio Access to API Services**, then check a save comes back
- [x] Upload the sounds with `python tools/audio/upload.py --group`
- [x] Upload the models and both icon sheets: all 486, on 29 December 2026, owned by the group. After changing a model or icon, take its line out of `MeshIds.luau` (or set `SHEET_ID` or `GLYPHS_ID` to 0), then `lune run tools/link_uploads prepare` and follow the note at the top of `tools/upload_assets.luau`
- [ ] Creator Hub > Data stores: set up the "right to be forgotten" templates `Player_{UserId}` and `Gift_{UserId}`, so Roblox can clear a player's save when asked
- [x] Create the shop items and put their numbers in `MonetizationConfig.luau`: 22 passes and 41 products, on 29 December 2026. The numbers are in that file, the prices in [[Robux products]]
- [ ] Creator Hub: take the 6 "Track:" and 22 "Gift:" products out of the Store tab. This cannot be done by script
- [ ] Give the passes and products pictures. They all have Roblox's plain one

## What players see if a step is missed

Seen in Studio on 25 December 2026, in a copy where the mesh and image calls fail:

| Missed | What happens |
|---|---|
| **Allow Mesh / Image APIs** is off | Every car is a plain box, trees are balls and cones, wraps never show, panels lose their cut corners, some garage parts are missing. Nothing crashes. Do not let anybody in like this |
| Models not uploaded, switch on | Everything looks right. The server builds the models itself, about 18 seconds after it starts |
| Icon sheet not sent again | The UFO and 2x cash icons come from the copy in the game file. Fine with the switch on |

## Who owns what

| Item | Owner | In a game of the group |
|---|---|---|
| 41 sounds | The group | Works. In a game owned by anybody else they are silent |
| 5 stand-in sounds | Roblox's library | Works |
| 484 models, both icon sheets | The group | Works |
| The 10 plant models and icon sheet uploaded first | UncommonMac (personal) | No longer used |

`tools/upload_assets.luau` uploads to the group. Run by Claude, it only works in a place whose Assistant permissions allow `asset:write`. The live game does, a loose file does not.

## Age ratings

Read in Roblox's own guide, dated 18 December 2026. Check it again before opening the game to everybody.

- A new game starts for players of **16 and over** only.
- To reach younger players the group's owner needs: a verified account, 2-step verification, the full questionnaire, and either two months of Roblox Plus or Premium, or 1,000 Robux held per game. The game is then judged after 100 plays by active players over 16 within 60 days, or sooner for 50,000 Robux held.
- Up to 10 friends can try it before it is released.

Honest answers for the questionnaire:

| Question | Answer |
|---|---|
| Violence | Yes. Masked raiders shoot at cars. Often and from far away, at vehicles with people in them. Nobody is hurt |
| Blood | None |
| Things to buy with Robux | Yes. No random items |
| Gambling | None |
| Players write or draw freely | Number plates: up to 8 letters and numbers, through Roblox's text filter |
| A place to hang out and chat | No |

## Ads

Leave them off for now. They need a public game, 2,000 different visitors a month, a verified owner with 2-step verification and an approved questionnaire. The game asks Roblox whether an advert is ready for the player, but not yet whether that player may be offered one (`AreAdsAllowed` in PolicyService). Add that before turning them on.
