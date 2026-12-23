--!strict
-- Things that can only be earned by playing. Never sold, and no effect on driving or pay.
export type Unlock = { id: string, kind: "title" | "style", name: string, slot: string?, choice: number? }

local UnlockConfig = {}

-- `choice` is the index in that StyleConfig slot. Append new choices there at the END: saves store the index.
UnlockConfig.List = {
	{ id = "t_courier", kind = "title", name = "Master Courier" },
	{ id = "t_regular", kind = "title", name = "Friendly Face" },
	{ id = "t_town", kind = "title", name = "Town Legend" },
	{ id = "t_harvest", kind = "title", name = "Harvest Hauler" },
	{ id = "t_neon", kind = "title", name = "Night Shift" },
	{ id = "t_frost", kind = "title", name = "Frost Runner" },
	{ id = "s_foil", kind = "style", name = "Foil finish", slot = "finish", choice = 5 },
	{ id = "s_tread", kind = "style", name = "Tread plate finish", slot = "finish", choice = 6 },
	{ id = "s_glass", kind = "style", name = "Frosted finish", slot = "finish", choice = 7 },
	{ id = "s_amber", kind = "style", name = "Amber windows", slot = "tint", choice = 8 },
	{ id = "s_pink", kind = "style", name = "Neon pink windows", slot = "tint", choice = 9 },
	{ id = "s_aqua", kind = "style", name = "Aqua windows", slot = "tint", choice = 10 },
} :: { Unlock }

UnlockConfig.ById = {} :: { [string]: Unlock }
for _, unlock in UnlockConfig.List do
	UnlockConfig.ById[unlock.id] = unlock
end

-- The unlock a style choice needs, or nil when anyone may fit it
function UnlockConfig.needed(slot: string, value: unknown): Unlock?
	for _, unlock in UnlockConfig.List do
		if unlock.slot == slot and unlock.choice == value then
			return unlock
		end
	end
	return nil
end

return UnlockConfig
