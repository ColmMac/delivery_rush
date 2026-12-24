---
tags: [project]
---

# Publishing

The step-by-step list is `docs/STUDIO_SESSION.md` in the project. In short:

- [ ] Publish to Roblox, **private** first
- [ ] Experience Settings > Security: turn on **Allow Mesh / Image APIs**. Without it, anything not uploaded shows as plain blocks, and **wraps never show**, uploaded or not
- [ ] Game Settings > Security: turn on **Studio Access to API Services**, then check a save comes back
- [ ] Upload the sounds with `python tools/audio/upload.py`
- [ ] Upload the new models: `lune run tools/link_uploads prepare`, then follow the note at the top of `tools/upload_assets.luau`. It skips the few plants and icons already uploaded. **All 32 cars must be sent again**, because their models changed. An older `build/UploadAssets.rbxl` has to be moved away first
- [ ] Shop items, if wanted. They stay hidden until their numbers are in `MonetizationConfig.luau`. The list to create is in [[Robux products]]. Keep to [[Shop and fairness]]
