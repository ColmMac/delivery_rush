---
tags: [project]
---

# Publishing

The step-by-step list is `docs/STUDIO_SESSION.md` in the project. In short:

- [ ] Publish to Roblox under the **group**, **private** first. The sounds belong to the group and are not allowed in a game owned by anyone else
- [ ] Experience Settings > Security: turn on **Allow Mesh / Image APIs**. Without it, anything not uploaded shows as plain blocks, and **wraps never show**, uploaded or not
- [ ] Game Settings > Security: turn on **Studio Access to API Services**, then check a save comes back
- [x] Upload the sounds with `python tools/audio/upload.py --group`
- [ ] Upload the new models: `lune run tools/link_uploads prepare`, then follow the note at the top of `tools/upload_assets.luau`. It skips the few plants and icons already uploaded. **All 32 cars must be sent again**, because their models changed. An older `build/UploadAssets.rbxl` has to be moved away first
- [ ] Creator Hub > Data stores: set up the "right to be forgotten" templates `Player_{UserId}` and `Gift_{UserId}`, so Roblox can clear a player's save when asked
- [ ] Shop items, if wanted. They stay hidden until their numbers are in `MonetizationConfig.luau`. The list to create is in [[Robux products]]. Keep to [[Shop and fairness]]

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
| 10 plant models, the icon sheet | UncommonMac (personal) | Works, unless **Asset Privacy** was on for that account when they were uploaded. Then the game needs permission for each |

`tools/upload_assets.luau` sends new models to the signed-in personal account too. Check that Asset Privacy is off before uploading (Creator Dashboard > Settings > Advanced). It also skips the icon sheet, because one is already noted. To send the new sheet, set `SHEET_ID` to 0 in `Icons.luau` before `prepare`, and empty `LATER` afterwards.

## Age ratings

Read in Roblox's own guide, dated 18 December 2026. Check it again before publishing.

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
