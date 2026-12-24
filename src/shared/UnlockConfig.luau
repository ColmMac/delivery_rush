--!strict
-- Looks and titles that are earned, none of which affect driving or pay. Those with `pass` are on the paid season track
-- (SeasonConfig); all the others can only be earned by playing and are never sold.
export type Unlock = { id: string, kind: "title" | "style", name: string, slot: string?, choice: number?, pass: boolean?, robux: string? }
-- robux: comes with a gamepass (its key in MonetizationConfig), for as long as the player has that

local StyleConfig = require(script.Parent.StyleConfig)

local UnlockConfig = {}

local function title(id: string, name: string, pass: boolean?): Unlock
	return { id = id, kind = "title", name = name, pass = pass }
end

-- `option` is the name of the choice in that StyleConfig slot
local function look(id: string, slot: string, option: string, name: string, pass: boolean?): Unlock
	for i, choice in StyleConfig.ByKey[slot].choices :: { any } do
		if choice.name == option then
			return { id = id, kind = "style", name = name, slot = slot, choice = i, pass = pass }
		end
	end
	error(`no {option} in {slot}`)
end

UnlockConfig.List = {
	title("t_courier", "Master Courier"),
	title("t_regular", "Friendly Face"),
	title("t_town", "Town Legend"),
	{ id = "t_vip", kind = "title", name = "VIP Courier", robux = "CourierPlus" },
	{ id = "t_club", kind = "title", name = "Courier Club", robux = "Club" },
	title("t_harvest", "Harvest Hauler"),
	title("t_neon", "Night Shift"),
	title("t_frost", "Frost Runner"),
	look("s_aqua", "tint", "Aqua", "Aqua windows"),
	look("s_pink", "tint", "Neon pink", "Neon pink windows"),
	look("s_amber", "tint", "Amber", "Amber windows"),
	look("s_icicles", "wrap", "Icicles", "Icicles wrap"),
	look("s_circuit", "wrap", "Circuit", "Circuit wrap"),
	look("s_tartan", "wrap", "Tartan", "Tartan wrap"),

	title("p_frost", "Blizzard Boss", true),
	look("p_snowdrift", "smoke", "Snowdrift", "Snowdrift smoke", true),
	look("p_arctic", "tint", "Arctic", "Arctic windows", true),
	look("p_frostbite", "flame", "Frostbite", "Frostbite flames", true),
	look("p_aurora", "glowStyle", "Aurora", "Aurora glow", true),
	look("p_snowman", "topper", "Snowman", "Snowman", true),
	look("p_blizzard", "wrap", "Blizzard", "Blizzard wrap", true),

	title("p_neon", "Neon Legend", true),
	look("p_haze", "smoke", "Neon haze", "Neon haze smoke", true),
	look("p_laser", "tint", "Laser", "Laser windows", true),
	look("p_plasma", "flame", "Plasma", "Plasma flames", true),
	look("p_arcade", "glowStyle", "Arcade", "Arcade glow", true),
	look("p_disco", "topper", "Disco ball", "Disco ball", true),
	look("p_synthwave", "wrap", "Synthwave", "Synthwave wrap", true),

	title("p_harvest", "Harvest Champion", true),
	look("p_bonfire", "smoke", "Bonfire", "Bonfire smoke", true),
	look("p_maple", "tint", "Maple", "Maple windows", true),
	look("p_hearth", "flame", "Hearth", "Hearth flames", true),
	look("p_embers", "glowStyle", "Embers", "Embers glow", true),
	look("p_pumpkin", "topper", "Pumpkin", "Pumpkin", true),
	look("p_leaves", "wrap", "Autumn leaves", "Autumn leaves wrap", true),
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
