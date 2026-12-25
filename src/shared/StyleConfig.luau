--!strict
--[[
	Everything a player can change about how a car looks, and the code that puts it on a model.

	A style is a small table saved per car, e.g. { paint = "d63430", wrap = 2, wheels = 7 }. Colours are
	six hex digits so any custom colour can be stored; missing entries mean "as it left the factory".
	The server uses `clean` on whatever a client sends, then `apply` on the car. Previews use `apply` too.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitFits = require(script.Parent.KitFits)
local PaintConfig = require(script.Parent.PaintConfig)
local VehicleGeometry = require(script.Parent.VehicleGeometry)

export type Style = { [string]: string | number }
export type Slot = { key: string, name: string, cost: number, kind: "color" | "choice", choices: { any }? }

local StyleConfig = {}

-- Saves store the place in a list, so once the game is out only ever add at the end. A cost of 0 means it is a season prize
-- (UnlockConfig): won, never bought, so there is nothing to pay for fitting it.
StyleConfig.Slots = {
	{ key = "paint", name = "Paint", cost = 250, kind = "color" },
	-- a pattern over the paint. `art` is drawn by tools/wraps, `ramp` holds its colours
	{
		key = "wrap",
		name = "Wraps",
		cost = 1000,
		kind = "choice",
		choices = {
			{
				name = "Racing stripes",
				art = "Stripes",
				cost = 800,
				ramp = { Color3.fromRGB(244, 244, 246), Color3.fromRGB(27, 29, 36), Color3.fromRGB(27, 29, 36) },
			},
			{ name = "Rally", art = "Rally", cost = 1200, ramp = { Color3.fromRGB(18, 58, 140), Color3.fromRGB(226, 59, 46), Color3.fromRGB(255, 197, 49) } },
			{ name = "Fade", art = "Fade", cost = 1600, ramp = { Color3.fromRGB(255, 61, 127), Color3.fromRGB(160, 44, 224), Color3.fromRGB(58, 28, 200) } },
			{
				name = "Chequers",
				art = "Checkers",
				cost = 2200,
				ramp = { Color3.fromRGB(21, 22, 27), Color3.fromRGB(138, 141, 150), Color3.fromRGB(244, 244, 246) },
			},
			{ name = "Camo", art = "Camo", cost = 2800, ramp = { Color3.fromRGB(75, 90, 53), Color3.fromRGB(47, 58, 36), Color3.fromRGB(138, 138, 88) } },
			{
				name = "Pixels",
				art = "Pixels",
				cost = 3600,
				ramp = { Color3.fromRGB(223, 228, 234), Color3.fromRGB(140, 152, 168), Color3.fromRGB(43, 51, 64) },
			},
			{ name = "Tiger", art = "Tiger", cost = 4500, ramp = { Color3.fromRGB(19, 19, 23), Color3.fromRGB(19, 19, 23), Color3.fromRGB(19, 19, 23) } },
			{
				name = "Flames",
				art = "Flames",
				cost = 6000,
				ramp = { Color3.fromRGB(255, 210, 60), Color3.fromRGB(255, 122, 26), Color3.fromRGB(211, 32, 28) },
			},
			{
				name = "Lightning",
				art = "Lightning",
				cost = 7500,
				ramp = { Color3.fromRGB(255, 225, 74), Color3.fromRGB(255, 246, 196), Color3.fromRGB(20, 22, 30) },
			},
			{
				name = "Splatter",
				art = "Splatter",
				cost = 9000,
				ramp = { Color3.fromRGB(50, 224, 196), Color3.fromRGB(255, 79, 163), Color3.fromRGB(255, 210, 60) },
			},
			{
				name = "Honeycomb",
				art = "Honeycomb",
				cost = 14000,
				ramp = { Color3.fromRGB(23, 24, 29), Color3.fromRGB(240, 169, 30), Color3.fromRGB(255, 211, 90) },
			},
			{
				name = "Galaxy",
				art = "Galaxy",
				cost = 35000,
				ramp = { Color3.fromRGB(13, 10, 42), Color3.fromRGB(122, 43, 208), Color3.fromRGB(255, 217, 244) },
			},
			-- Animated: `glow` is how the lights in it move, see Paintwork. The first colour is the dark body, the others light up.
			{
				name = "Equaliser",
				art = "Equaliser",
				cost = 60000,
				ramp = { Color3.fromRGB(14, 12, 22), Color3.fromRGB(60, 255, 120), Color3.fromRGB(255, 50, 120) },
				glow = { moves = "bars" },
			},
			{
				name = "Storm",
				art = "Storm",
				cost = 75000,
				ramp = { Color3.fromRGB(7, 9, 20), Color3.fromRGB(70, 90, 255), Color3.fromRGB(190, 220, 255) },
				glow = { moves = "strike", dim = 0.1, strength = 110 },
			},
			{
				name = "Data rain",
				art = "DataRain",
				cost = 90000,
				ramp = { Color3.fromRGB(4, 14, 10), Color3.fromRGB(20, 220, 90), Color3.fromRGB(170, 255, 190) },
				glow = { moves = "chase", speed = 0.45, tail = 4 },
			},
			{
				name = "Magma",
				art = "Magma",
				cost = 120000,
				ramp = { Color3.fromRGB(22, 14, 14), Color3.fromRGB(255, 60, 8), Color3.fromRGB(255, 180, 40) },
				glow = { moves = "flow", speed = 0.22, rest = 0.18 },
			},
			-- the next two are sold for Robux only (`pass` is their key in MonetizationConfig)
			{
				name = "Hex pulse",
				art = "HexPulse",
				cost = 0,
				pass = "HexPulseWrap",
				ramp = { Color3.fromRGB(12, 14, 24), Color3.fromRGB(0, 140, 255), Color3.fromRGB(110, 240, 255) },
				glow = { moves = "chase", speed = 0.32, tail = 5 },
			},
			{
				name = "Nebula",
				art = "Nebula",
				cost = 0,
				pass = "NebulaWrap",
				ramp = { Color3.fromRGB(10, 8, 32), Color3.fromRGB(150, 40, 255), Color3.fromRGB(80, 220, 255) },
				glow = { moves = "flow", speed = 0.16, rest = 0.12 },
			},
			{
				name = "Icicles",
				art = "Icicles",
				cost = 0,
				ramp = { Color3.fromRGB(242, 249, 255), Color3.fromRGB(168, 216, 255), Color3.fromRGB(95, 180, 242) },
			},
			{
				name = "Blizzard",
				art = "Blizzard",
				cost = 0,
				ramp = { Color3.fromRGB(244, 251, 255), Color3.fromRGB(143, 208, 255), Color3.fromRGB(191, 230, 255) },
			},
			{
				name = "Circuit",
				art = "Circuit",
				cost = 0,
				ramp = { Color3.fromRGB(40, 240, 255), Color3.fromRGB(138, 123, 255), Color3.fromRGB(255, 63, 180) },
			},
			{
				name = "Synthwave",
				art = "Synthwave",
				cost = 0,
				ramp = { Color3.fromRGB(42, 15, 94), Color3.fromRGB(255, 61, 154), Color3.fromRGB(255, 212, 90) },
			},
			{ name = "Tartan", art = "Tartan", cost = 0, ramp = { Color3.fromRGB(140, 28, 31), Color3.fromRGB(29, 59, 44), Color3.fromRGB(242, 193, 78) } },
			{
				name = "Autumn leaves",
				art = "Leaves",
				cost = 0,
				ramp = { Color3.fromRGB(232, 100, 27), Color3.fromRGB(194, 42, 26), Color3.fromRGB(245, 176, 46) },
			},
			{
				name = "Airmail",
				art = "Airmail",
				cost = 0,
				pass = "StarterPack",
				ramp = { Color3.fromRGB(244, 241, 232), Color3.fromRGB(206, 40, 46), Color3.fromRGB(32, 72, 156) },
			},
			{
				name = "Gilded",
				art = "Gilded",
				cost = 0,
				pass = "CourierPlus",
				ramp = { Color3.fromRGB(14, 13, 16), Color3.fromRGB(196, 138, 40), Color3.fromRGB(255, 222, 130) },
				glow = { moves = "chase", speed = 0.22, tail = 5 },
			},
		},
	},
	{
		key = "wrapTone",
		name = "Wrap colours",
		cost = 400,
		kind = "choice",
		choices = {
			{ name = "Mono", cost = 400, ramp = { Color3.fromRGB(244, 244, 246), Color3.fromRGB(138, 141, 150), Color3.fromRGB(21, 22, 27) } },
			{ name = "Crimson", cost = 400, ramp = { Color3.fromRGB(58, 7, 12), Color3.fromRGB(211, 32, 28), Color3.fromRGB(255, 138, 112) } },
			{ name = "Ocean", cost = 400, ramp = { Color3.fromRGB(11, 35, 80), Color3.fromRGB(31, 122, 224), Color3.fromRGB(143, 224, 255) } },
			{ name = "Forest", cost = 400, ramp = { Color3.fromRGB(22, 48, 31), Color3.fromRGB(63, 138, 60), Color3.fromRGB(200, 224, 138) } },
			{ name = "Sunset", cost = 800, ramp = { Color3.fromRGB(90, 26, 120), Color3.fromRGB(255, 79, 94), Color3.fromRGB(255, 194, 74) } },
			{ name = "Candy", cost = 800, ramp = { Color3.fromRGB(255, 95, 176), Color3.fromRGB(255, 182, 220), Color3.fromRGB(111, 216, 255) } },
			{ name = "Toxic", cost = 1200, ramp = { Color3.fromRGB(16, 36, 12), Color3.fromRGB(93, 255, 46), Color3.fromRGB(242, 255, 74) } },
			{ name = "Royal", cost = 1500, ramp = { Color3.fromRGB(42, 15, 94), Color3.fromRGB(138, 61, 240), Color3.fromRGB(240, 194, 74) } },
			{ name = "Volt", cost = 2500, ramp = { Color3.fromRGB(16, 18, 24), Color3.fromRGB(40, 240, 255), Color3.fromRGB(244, 255, 255) } },
			{ name = "Gold", cost = 8000, ramp = { Color3.fromRGB(106, 67, 16), Color3.fromRGB(232, 172, 50), Color3.fromRGB(255, 240, 180) } },
		},
	},
	{ key = "accent", name = "Second colour", cost = 200, kind = "color" }, -- only on cars that have one
	{
		key = "wheels",
		name = "Wheels",
		cost = 600,
		kind = "choice",
		choices = {
			{ name = "Steel", cost = 200 },
			{ name = "Five", cost = 500 },
			{ name = "Multi", cost = 700 },
			{ name = "Rugged", cost = 900 },
			{ name = "Twin", cost = 1200 },
			{ name = "Disc", cost = 1600 },
			{ name = "Wire", cost = 2200 },
			{ name = "Dish", cost = 3200 },
			{ name = "Turbine", cost = 4500 },
			{ name = "Star", cost = 6500 },
			{ name = "Blade", cost = 9000 },
			{ name = "Mesh", cost = 14000 },
			{ name = "Snowflake", cost = 20000 },
			{ name = "Sawblade", cost = 40000 },
		},
	},
	{ key = "rim", name = "Wheel colour", cost = 200, kind = "color" },
	{
		key = "tint",
		name = "Windows",
		cost = 300,
		kind = "choice",
		choices = {
			{ name = "Smoke", color = Color3.fromRGB(22, 29, 40), clear = 0.4 },
			{ name = "Limo", color = Color3.fromRGB(6, 7, 9), clear = 0.1 },
			{ name = "Ice", color = Color3.fromRGB(120, 168, 200), clear = 0.5, cost = 500 },
			{ name = "Ember", color = Color3.fromRGB(120, 34, 30), clear = 0.35, cost = 800 },
			{ name = "Violet", color = Color3.fromRGB(74, 44, 130), clear = 0.35, cost = 800 },
			{ name = "Emerald", color = Color3.fromRGB(18, 92, 66), clear = 0.35, cost = 800 },
			{ name = "Gold", color = Color3.fromRGB(150, 108, 38), clear = 0.35, cost = 3000 },
			{ name = "Aqua", color = Color3.fromRGB(30, 190, 200), clear = 0.4, cost = 0 },
			{ name = "Neon pink", color = Color3.fromRGB(226, 48, 150), clear = 0.4, cost = 0 },
			{ name = "Amber", color = Color3.fromRGB(214, 128, 20), clear = 0.4, cost = 0 },
			{ name = "Arctic", color = Color3.fromRGB(222, 238, 255), clear = 0.3, cost = 0 },
			{ name = "Laser", color = Color3.fromRGB(128, 255, 44), clear = 0.4, cost = 0 },
			{ name = "Maple", color = Color3.fromRGB(196, 58, 14), clear = 0.35, cost = 0 },
		},
	},
	{ key = "glow", name = "Underglow", cost = 1500, kind = "color" },
	-- how the underglow moves, see StyleConfig.glowAt. Those with colours of their own do not use the one above
	{
		key = "glowStyle",
		name = "Glow style",
		cost = 3000,
		kind = "choice",
		choices = {
			{ name = "Breathe", cost = 3000, moves = "breathe" },
			{ name = "Rev", cost = 7000, moves = "rev" },
			{
				name = "Molten",
				cost = 25000,
				moves = "flow",
				colors = {
					Color3.fromRGB(255, 196, 70),
					Color3.fromRGB(255, 104, 16),
					Color3.fromRGB(186, 26, 6),
					Color3.fromRGB(255, 88, 12),
					Color3.fromRGB(110, 12, 4),
				},
				flow = { turn = 16, sway = 0.16 },
			},
			{
				name = "Starlight",
				cost = 25000,
				moves = "flow",
				colors = { Color3.fromRGB(150, 186, 255), Color3.fromRGB(62, 84, 255), Color3.fromRGB(92, 44, 214), Color3.fromRGB(34, 24, 120) },
				flow = { turn = 11, sway = 0.08, stars = true },
			},
			{
				name = "Rainbow",
				cost = 0,
				pass = "RainbowGlow",
				moves = "rainbow",
				colors = {
					Color3.fromRGB(255, 48, 48),
					Color3.fromRGB(255, 208, 32),
					Color3.fromRGB(48, 255, 80),
					Color3.fromRGB(48, 160, 255),
					Color3.fromRGB(208, 64, 255),
				},
			},
			{
				name = "Thunder",
				cost = 0,
				pass = "ThunderGlow",
				moves = "flow",
				colors = {
					Color3.fromRGB(206, 240, 255),
					Color3.fromRGB(56, 150, 255),
					Color3.fromRGB(18, 48, 170),
					Color3.fromRGB(10, 18, 70),
					Color3.fromRGB(10, 18, 70),
				},
				flow = { turn = 110, sway = 0 },
			},
			{
				name = "Aurora",
				cost = 0,
				moves = "cycle",
				colors = { Color3.fromRGB(48, 255, 192), Color3.fromRGB(64, 176, 255), Color3.fromRGB(160, 112, 255) },
			},
			{
				name = "Arcade",
				cost = 0,
				moves = "cycle",
				colors = { Color3.fromRGB(255, 48, 176), Color3.fromRGB(48, 232, 255), Color3.fromRGB(255, 224, 64) },
			},
			{
				name = "Embers",
				cost = 0,
				moves = "cycle",
				colors = { Color3.fromRGB(255, 122, 24), Color3.fromRGB(255, 48, 16), Color3.fromRGB(255, 184, 48) },
			},
		},
	},
	-- effects while driving, drawn by CarEffects. `colors` runs from fresh to faded; glitter adds sparkles. The best ones also
	-- have a bright `core`, `bits` flying off (see BITS there), `arcs` of lightning, or skid marks lit from within (`bright`)
	{
		key = "smoke",
		name = "Tyre smoke",
		cost = 1200,
		kind = "choice",
		choices = {
			{ name = "Charcoal", cost = 800, colors = { Color3.fromRGB(42, 43, 48), Color3.fromRGB(74, 76, 84) } },
			{ name = "Crimson", cost = 1200, colors = { Color3.fromRGB(216, 40, 30), Color3.fromRGB(255, 138, 122) } },
			{ name = "Ocean", cost = 1200, colors = { Color3.fromRGB(31, 111, 232), Color3.fromRGB(160, 220, 255) } },
			{ name = "Violet", cost = 1500, colors = { Color3.fromRGB(122, 44, 240), Color3.fromRGB(210, 168, 255) } },
			{ name = "Hot pink", cost = 1500, colors = { Color3.fromRGB(255, 58, 156), Color3.fromRGB(255, 192, 226) } },
			{ name = "Toxic", cost = 2800, colors = { Color3.fromRGB(77, 255, 31), Color3.fromRGB(216, 255, 106) } },
			{ name = "Sunset", cost = 6000, colors = { Color3.fromRGB(255, 200, 60), Color3.fromRGB(255, 90, 58), Color3.fromRGB(138, 44, 192) } },
			{
				name = "Bubblegum",
				cost = 9000,
				colors = { Color3.fromRGB(255, 106, 184), Color3.fromRGB(255, 255, 255), Color3.fromRGB(98, 214, 255) },
				glitter = Color3.fromRGB(255, 255, 255),
			},
			{
				name = "Molten",
				cost = 30000,
				colors = { Color3.fromRGB(150, 104, 88), Color3.fromRGB(88, 74, 72), Color3.fromRGB(58, 54, 58) },
				core = { Color3.fromRGB(255, 206, 96), Color3.fromRGB(255, 84, 16) },
				bits = { kind = "ember", color = Color3.fromRGB(255, 142, 38) },
			},
			{
				name = "Starlight",
				cost = 30000,
				colors = { Color3.fromRGB(126, 142, 255), Color3.fromRGB(82, 80, 206), Color3.fromRGB(58, 46, 150) },
				core = { Color3.fromRGB(190, 206, 255), Color3.fromRGB(104, 96, 255) },
				bits = { kind = "star", color = Color3.fromRGB(236, 240, 255) },
			},
			{
				name = "Rainbow",
				cost = 0,
				pass = "RainbowSmoke",
				colors = {
					Color3.fromRGB(255, 48, 48),
					Color3.fromRGB(255, 176, 32),
					Color3.fromRGB(244, 255, 48),
					Color3.fromRGB(48, 255, 80),
					Color3.fromRGB(48, 160, 255),
					Color3.fromRGB(176, 64, 255),
				},
			},
			{
				name = "Thunder",
				cost = 0,
				pass = "ThunderSmoke",
				colors = { Color3.fromRGB(128, 150, 200), Color3.fromRGB(80, 92, 134), Color3.fromRGB(56, 64, 98) },
				core = { Color3.fromRGB(84, 176, 255), Color3.fromRGB(24, 84, 255) },
				bits = { kind = "streak", color = Color3.fromRGB(84, 180, 255) },
			},
			{
				name = "Snowdrift",
				cost = 0,
				colors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(207, 234, 255) },
				glitter = Color3.fromRGB(232, 247, 255),
			},
			{
				name = "Neon haze",
				cost = 0,
				colors = { Color3.fromRGB(40, 240, 255), Color3.fromRGB(160, 48, 255), Color3.fromRGB(255, 48, 176) },
				glitter = Color3.fromRGB(143, 248, 255),
			},
			{
				name = "Bonfire",
				cost = 0,
				colors = { Color3.fromRGB(255, 176, 48), Color3.fromRGB(232, 80, 26), Color3.fromRGB(106, 42, 20) },
				glitter = Color3.fromRGB(255, 207, 80),
			},
		},
	},
	{
		key = "flame",
		name = "Nitro flames",
		cost = 1500,
		kind = "choice",
		choices = {
			{ name = "Red hot", cost = 1500, colors = { Color3.fromRGB(255, 208, 112), Color3.fromRGB(255, 26, 16) } },
			{ name = "Slime", cost = 2500, colors = { Color3.fromRGB(232, 255, 112), Color3.fromRGB(40, 224, 16) } },
			{ name = "Violet", cost = 4000, colors = { Color3.fromRGB(240, 176, 255), Color3.fromRGB(122, 32, 255) } },
			{ name = "Gold", cost = 9000, colors = { Color3.fromRGB(255, 251, 208), Color3.fromRGB(255, 168, 0) } },
			{
				name = "Molten",
				cost = 28000,
				colors = { Color3.fromRGB(255, 190, 64), Color3.fromRGB(255, 92, 14), Color3.fromRGB(150, 16, 6) },
				core = { Color3.fromRGB(255, 255, 238), Color3.fromRGB(255, 222, 120) },
				bits = { kind = "ember", color = Color3.fromRGB(255, 160, 48) },
			},
			{
				name = "Starlight",
				cost = 28000,
				colors = { Color3.fromRGB(160, 196, 255), Color3.fromRGB(84, 92, 255), Color3.fromRGB(98, 40, 214) },
				core = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(196, 214, 255) },
				bits = { kind = "star", color = Color3.fromRGB(255, 250, 226) },
			},
			{
				name = "Rainbow",
				cost = 0,
				pass = "RainbowFlames",
				colors = {
					Color3.fromRGB(255, 48, 48),
					Color3.fromRGB(255, 208, 32),
					Color3.fromRGB(48, 255, 80),
					Color3.fromRGB(48, 160, 255),
					Color3.fromRGB(208, 64, 255),
				},
			},
			{
				name = "Thunder",
				cost = 0,
				pass = "ThunderFlames",
				colors = { Color3.fromRGB(120, 214, 255), Color3.fromRGB(32, 112, 255), Color3.fromRGB(24, 40, 180) },
				core = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 226, 255) },
				arcs = Color3.fromRGB(170, 230, 255),
				bits = { kind = "streak", color = Color3.fromRGB(170, 230, 255) },
			},
			{ name = "Frostbite", cost = 0, colors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(95, 200, 255) } },
			{ name = "Plasma", cost = 0, colors = { Color3.fromRGB(40, 240, 255), Color3.fromRGB(255, 32, 176) } },
			{ name = "Hearth", cost = 0, colors = { Color3.fromRGB(255, 240, 160), Color3.fromRGB(255, 106, 16), Color3.fromRGB(160, 24, 8) } },
		},
	},
	{
		key = "marks",
		name = "Skid marks",
		cost = 1500,
		kind = "choice",
		choices = {
			{ name = "Crimson", cost = 1500, colors = { Color3.fromRGB(255, 42, 32) } },
			{ name = "Ocean", cost = 1500, colors = { Color3.fromRGB(42, 128, 255) } },
			{ name = "Hot pink", cost = 2000, colors = { Color3.fromRGB(255, 48, 160) } },
			{ name = "Slime", cost = 3000, colors = { Color3.fromRGB(80, 255, 48) } },
			{ name = "Gold", cost = 8000, colors = { Color3.fromRGB(255, 192, 48) } },
			{
				name = "Molten",
				cost = 25000,
				colors = {
					Color3.fromRGB(255, 196, 84),
					Color3.fromRGB(255, 104, 18),
					Color3.fromRGB(176, 30, 8),
					Color3.fromRGB(58, 16, 12),
					Color3.fromRGB(24, 20, 20),
					Color3.fromRGB(18, 18, 20),
				},
				bright = true,
				core = { Color3.fromRGB(255, 250, 214), Color3.fromRGB(255, 150, 40) },
				coreLife = 2.4,
				bits = { kind = "ember", color = Color3.fromRGB(255, 150, 42) },
			},
			{
				name = "Starlight",
				cost = 25000,
				colors = { Color3.fromRGB(214, 226, 255), Color3.fromRGB(110, 140, 255), Color3.fromRGB(92, 62, 220), Color3.fromRGB(42, 28, 120) },
				bright = true,
				bits = { kind = "star", color = Color3.fromRGB(255, 252, 236) },
			},
			{
				name = "Rainbow",
				cost = 0,
				pass = "RainbowMarks",
				colors = {
					Color3.fromRGB(255, 48, 48),
					Color3.fromRGB(255, 208, 32),
					Color3.fromRGB(48, 255, 80),
					Color3.fromRGB(48, 160, 255),
					Color3.fromRGB(208, 64, 255),
				},
			},
			{
				name = "Thunder",
				cost = 0,
				pass = "ThunderMarks",
				colors = { Color3.fromRGB(24, 78, 214), Color3.fromRGB(18, 50, 160), Color3.fromRGB(14, 30, 100), Color3.fromRGB(12, 18, 56) },
				bright = true,
				core = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 224, 255) },
				coreLife = 7,
				zigzag = true,
				bits = { kind = "streak", color = Color3.fromRGB(84, 180, 255) },
			},
		},
	},
	-- body kits: `model` is a template in ReplicatedStorage.Assets.Parts, made by tools/parts
	{
		key = "spoiler",
		name = "Spoiler",
		cost = 800,
		kind = "choice",
		choices = {
			{ name = "Lip", model = "SpoilerLip", cost = 400 },
			{ name = "Ducktail", model = "SpoilerDucktail", cost = 900 },
			{ name = "Street wing", model = "SpoilerStreet", cost = 1600 },
			{ name = "GT wing", model = "SpoilerGT", cost = 6000 },
			{ name = "Swan neck", model = "SpoilerSwan", cost = 15000 },
		},
	},
	{
		key = "bumper",
		name = "Bumper",
		cost = 800,
		kind = "choice",
		choices = {
			{ name = "Street lip", model = "BumperStreet", cost = 700 },
			{ name = "Race splitter", model = "BumperRace", cost = 1800 },
			{ name = "Time attack", model = "BumperAttack", cost = 8000 },
		},
	},
	{
		key = "skirts",
		name = "Skirts",
		cost = 800,
		kind = "choice",
		choices = {
			{ name = "Street", model = "SkirtsStreet", cost = 600 },
			{ name = "Race", model = "SkirtsRace", cost = 1500 },
			{ name = "Vented", model = "SkirtsVented", cost = 6000 },
		},
	},
	{
		key = "topper",
		name = "Hats",
		cost = 800,
		kind = "choice",
		choices = {
			{ name = "Traffic cone", model = "TopperCone", cost = 300 },
			{ name = "Taxi sign", model = "TopperTaxi", cost = 600 },
			{ name = "Party hat", model = "TopperParty", cost = 900 },
			{ name = "Cat ears", model = "TopperCat", cost = 1400 },
			{ name = "Propeller cap", model = "TopperPropeller", cost = 2200 },
			{ name = "Shark fin", model = "TopperShark", cost = 3200 },
			{ name = "Pizza", model = "TopperPizza", cost = 4500 },
			{ name = "Rubber duck", model = "TopperDuck", cost = 6000 },
			{ name = "Viking helmet", model = "TopperViking", cost = 9000 },
			{ name = "Wizard hat", model = "TopperWizard", cost = 14000 },
			{ name = "Halo", model = "TopperHalo", cost = 25000 },
			{ name = "Crown", model = "TopperCrown", cost = 100000 },
			{ name = "Snowman", model = "TopperSnowman", cost = 0 },
			{ name = "Disco ball", model = "TopperDisco", cost = 0 },
			{ name = "Pumpkin", model = "TopperPumpkin", cost = 0 },
		},
	},
} :: { Slot }

StyleConfig.ByKey = {} :: { [string]: Slot }
for _, slot in StyleConfig.Slots do
	StyleConfig.ByKey[slot.key] = slot
end

-- The bright colours that suit a neon tube
StyleConfig.GlowColors = {
	Color3.fromRGB(60, 225, 255),
	Color3.fromRGB(40, 90, 255),
	Color3.fromRGB(160, 60, 255),
	Color3.fromRGB(255, 50, 170),
	Color3.fromRGB(255, 45, 45),
	Color3.fromRGB(255, 130, 30),
	Color3.fromRGB(255, 225, 60),
	Color3.fromRGB(70, 255, 90),
	Color3.fromRGB(25, 235, 160),
	Color3.fromRGB(255, 255, 255),
}

-- A value this slot accepts, or nil. "" always means "back to factory".
function StyleConfig.clean(key: unknown, value: unknown): (string | number)?
	local slot = if type(key) == "string" then StyleConfig.ByKey[key] else nil
	if not slot then
		return nil
	end
	if value == "" then
		return ""
	elseif slot.kind == "color" then
		return if type(value) == "string" and #value == 6 and value:match("^%x+$") then value:lower() else nil
	end
	local choices = slot.choices :: { any }
	return if type(value) == "number" and value == value and value % 1 == 0 and choices[value] then value else nil
end

-- Rebuilds a stored style, dropping anything unknown
function StyleConfig.cleanAll(raw: unknown): Style
	local out: Style = {}
	if type(raw) == "table" then
		for key, value in raw :: any do
			local good = StyleConfig.clean(key, value)
			if good and good ~= "" then
				out[key] = good
			end
		end
	end
	return out
end

-- What one value of a slot costs. Taking something off is free.
function StyleConfig.cost(key: string, value: (string | number)?): number
	local slot = StyleConfig.ByKey[key]
	if not value or value == "" then
		return 0
	end
	local option = if type(value) == "number" and slot.choices then slot.choices[value] else nil
	return if option and option.cost then option.cost else slot.cost
end

-- How a bought look is remembered: "wrap:3", "paint:d63430"
function StyleConfig.lookId(key: string, value: string | number): string
	return `{key}:{value}`
end

-- The Robux item a look belongs to, or nil for the ones earned by playing
function StyleConfig.passFor(key: string, value: (string | number)?): string?
	local choices = StyleConfig.ByKey[key].choices
	local option = if choices and type(value) == "number" then choices[value] else nil
	return if option then option.pass else nil
end

-- The other way round: which look a Robux item is, as its slot and place in the list
function StyleConfig.lookOf(pass: string): (string?, number?)
	for _, slot in StyleConfig.Slots :: { any } do
		for i, option in slot.choices or {} do
			if option.pass == pass then
				return slot.key, i
			end
		end
	end
	return nil, nil
end

-- Only about cash. Season prizes and Robux looks cost none: see UnlockConfig and passFor for who has them
function StyleConfig.owns(looks: { [string]: boolean }, key: string, value: (string | number)?): boolean
	return StyleConfig.cost(key, value) == 0 or looks[StyleConfig.lookId(key, value :: any)] == true
end

-- Every look worth paying for in a style becomes the player's, for all their cars
function StyleConfig.keep(looks: { [string]: boolean }, style: Style)
	for key, value in style do
		if StyleConfig.cost(key, value) > 0 then
			looks[StyleConfig.lookId(key, value)] = true
		end
	end
end

-- What changing `current` into `wanted` costs, and the slots that differ. A look is paid for once.
function StyleConfig.price(current: Style, wanted: Style, looks: { [string]: boolean }): (number, { string })
	local cost, changed = 0, {}
	for _, slot in StyleConfig.Slots do
		local value = wanted[slot.key]
		if (current[slot.key] or "") ~= (value or "") then
			table.insert(changed, slot.key)
			cost += if StyleConfig.owns(looks, slot.key, value) then 0 else StyleConfig.cost(slot.key, value)
		end
	end
	return cost, changed
end

function StyleConfig.has(id: string, key: string): boolean
	if key == "accent" then
		return VehicleGeometry[id].accent
	elseif key == "spoiler" then
		return not KitFits[id].wing -- some cars leave the factory with one
	elseif key == "topper" then
		return not VehicleGeometry[id].open -- needs a roof to sit on
	end
	return true
end

function StyleConfig.fromPaintIndex(index: unknown): string?
	local paint = if type(index) == "number" then PaintConfig[index] else nil
	return if paint then paint.color:ToHex() else nil
end

local function color(value: (string | number)?): Color3?
	if type(value) ~= "string" then
		return nil
	end
	local ok, result = pcall(Color3.fromHex, value)
	return if ok then result else nil
end

-- The entry a stored value stands for, or nil
local function choice(key: string, value: any): any
	return if type(value) == "number" then (StyleConfig.ByKey[key].choices :: { any })[value] else nil
end

StyleConfig.choice = choice

-- Set by the client (Paintwork) to draw wraps on the painted part of a body. The server only leaves a note on it of which one,
-- and each player's device draws that for itself.
StyleConfig.paintwork = nil :: ((BasePart) -> ())?

local function noteWrap(paint: BasePart, style: Style)
	local tone = if choice("wrapTone", style.wrapTone) then style.wrapTone else 0
	paint:SetAttribute("Wrap", if choice("wrap", style.wrap) then `{style.wrap}/{tone}` else nil)
	if StyleConfig.paintwork then
		StyleConfig.paintwork(paint)
	end
end

-- Colour and strength (0 to 1) of the underglow at a moment. speed is how hard the car is going, 0 to 1.
function StyleConfig.glowAt(option: any, tone: Color3, now: number, speed: number): (Color3, number)
	if not option then
		return tone, 1
	elseif option.moves == "breathe" then
		return tone, 0.65 + 0.35 * math.sin(now * 1.8)
	elseif option.moves == "rev" then
		return tone, 0.3 + 0.7 * math.clamp(speed, 0, 1)
	end
	local colors = option.colors
	local at = now * (if option.moves == "rainbow" then 0.55 else 0.4) % #colors
	local i = math.floor(at)
	return colors[i + 1]:Lerp(colors[(i + 1) % #colors + 1], at - i), 1
end

-- Swaps the rims for another design, keeping each one fixed to its tyre
local function fitWheels(model: Model, id: string, name: string)
	local rims = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("Rims")
	local source = rims and rims:FindFirstChild(name)
	local wheels = model:FindFirstChild("Wheels")
	if not source or not source:IsA("BasePart") or not wheels then
		return
	end
	local g = VehicleGeometry[id]
	local scale = Vector3.new(g.tyre, g.wheel, g.wheel)
	for _, wheel in wheels:GetChildren() do
		local tyre, old = wheel:FindFirstChild("Tyre") :: BasePart?, wheel:FindFirstChild("Rim") :: BasePart?
		if tyre and old and old:GetAttribute("Design") ~= name then
			local new = source:Clone()
			new.Name = "Rim"
			new.Size = source.Size * scale
			new.CFrame = tyre.CFrame * CFrame.new(source.Position * scale)
			new.Color, new.Material, new.Reflectance = old.Color, old.Material, old.Reflectance
			new.Anchored = old.Anchored
			new:SetAttribute("Design", name)
			new:SetAttribute("Factory", old:GetAttribute("Factory"))
			old:Destroy()
			new.Parent = wheel
			if tyre:FindFirstChild("Hub") then
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = tyre, new
				weld.Parent = new
			end
		end
	end
end

StyleConfig.GlowLamp = 1.6 -- brightness of each lamp under a car

-- Four small lamps under the body, one towards each side. Nothing solid: the soft light on the road is laid there by each
-- player's own device, see Underglow
local function fitGlow(model: Model, id: string, tone: Color3?, moves: number)
	model:SetAttribute("GlowTone", tone)
	local old = model:FindFirstChild("Underglow")
	if old and tone and old:GetAttribute("Tone") == tone and old:GetAttribute("Moves") == moves then
		return
	elseif old then
		old:Destroy()
	end
	local chassis = model:FindFirstChild("Chassis") :: BasePart?
	if not tone or not chassis then
		return
	end
	local g = VehicleGeometry[id]
	local folder = Instance.new("Model")
	folder.Name = "Underglow"
	folder:SetAttribute("Tone", tone)
	folder:SetAttribute("Moves", moves)
	local base = Instance.new("Part")
	base.Name = "Lamps"
	base.Size = Vector3.new(1, 0.1, 1)
	base.CFrame = model:GetPivot() * CFrame.new(0, 0.6, (g.front + g.back) / 2)
	base.CanCollide, base.CanTouch, base.CanQuery, base.Massless, base.CastShadow = false, false, false, true, false
	base.Transparency = 1
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = chassis, base
	weld.Parent = base
	local x, z = g.width / 2 - 0.4, g.length / 2 - 1.2
	for _, at in { Vector3.new(x, 0, 0), Vector3.new(-x, 0, 0), Vector3.new(0, 0, z), Vector3.new(0, 0, -z) } do
		local point = Instance.new("Attachment")
		point.Position = at
		point:SetAttribute("Angle", math.deg(math.atan2(at.Z, at.X)))
		local lamp = Instance.new("PointLight")
		lamp.Color, lamp.Brightness, lamp.Range, lamp.Shadows = tone, StyleConfig.GlowLamp, 9, false
		lamp.Parent = point
		point.Parent = base
	end
	base.Parent = folder
	folder.Parent = model
end

-- Where a kit goes on this car, as frames relative to the model's pivot, and how it is stretched to fit
local function kitPlaces(id: string, key: string): ({ CFrame }, Vector3)
	local g, fit = VehicleGeometry[id], KitFits[id]
	if key == "spoiler" then
		return { CFrame.new(fit.tail) }, Vector3.new(g.width * 0.84, 1, 1)
	elseif key == "bumper" then
		return { CFrame.new(0, g.clearance - 0.02, g.front - 0.12) }, Vector3.new(fit.nose, 1, 1)
	elseif key == "skirts" then
		local from, to = g.axles[1] + g.wheel / 2 + 0.35, g.axles[2] - g.wheel / 2 - 0.35
		local x, y, z = g.width / 2 - 0.45, g.clearance, (from + to) / 2
		return { CFrame.new(x, y, z), CFrame.new(-x, y, z) * CFrame.Angles(0, math.pi, 0) }, Vector3.new(1, 1, to - from)
	end
	return { CFrame.new(0, fit.roof.Y - 0.06, math.min(fit.roof.Z, 2)) }, Vector3.one * (g.width / 7)
end

-- Puts the hat of a car this far from its place on the roof. Without `by`: where the model says it belongs, which is on top
-- of the parcel while there is one (VehicleService sets HatLift)
function StyleConfig.liftHat(model: Model, by: Vector3?)
	local hat = model:FindFirstChild("Kit_topper")
	local lift = by or model:GetAttribute("HatLift") or Vector3.zero
	for _, part in if hat then hat:GetChildren() else {} do
		local weld = part:FindFirstChildOfClass("Weld")
		if weld then
			weld.C0 = (weld:GetAttribute("Rest") :: CFrame) + lift
		end
	end
end

-- Where the bottom of its hat is on this car, from the model's pivot
function StyleConfig.hatSpot(id: string): Vector3
	return kitPlaces(id, "topper")[1].Position
end

-- Bolts a spoiler, bumper, skirts or hat on, in the car's own colours
local function fitKit(model: Model, id: string, key: string, option: any)
	local label = `Kit_{key}`
	local old = model:FindFirstChild(label)
	if old and (not option or old:GetAttribute("Design") ~= option.model) then
		old:Destroy()
		old = nil
	end
	local chassis = model:FindFirstChild("Chassis") :: BasePart?
	local body = model:FindFirstChild("Body")
	local templates = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("Parts")
	local source = option and templates and templates:FindFirstChild(option.model)
	if not option or not chassis or not body or not source then
		return
	end
	local kit = old
	if not kit then
		local folder = Instance.new("Model")
		folder.Name = label
		folder:SetAttribute("Design", option.model)
		local places, scale = kitPlaces(id, key)
		local pivot = model:GetPivot()
		for _, place in places do
			for _, piece in source:GetChildren() do
				if piece:IsA("BasePart") then
					local part = piece:Clone()
					part.Size = piece.Size * scale
					part.CFrame = pivot * place * CFrame.new(piece.Position * scale)
					part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, false, true
					if key == "topper" then -- a hat can be moved: see liftHat
						local weld = Instance.new("Weld")
						weld.C0 = chassis.CFrame:ToObjectSpace(part.CFrame)
						weld:SetAttribute("Rest", weld.C0)
						weld.Part0, weld.Part1 = chassis, part
						weld.Parent = part
					else
						local weld = Instance.new("WeldConstraint")
						weld.Part0, weld.Part1 = chassis, part
						weld.Parent = part
					end
					part.Parent = folder
				end
			end
		end
		folder.Parent = model
		kit = folder
		if key == "topper" then
			StyleConfig.liftHat(model)
		end
	end
	local paint = body:FindFirstChild("Paint") :: BasePart?
	local accent = (body:FindFirstChild("Accent") or paint) :: BasePart?
	for _, part in (kit :: Instance):GetChildren() do
		local like = if part.Name == "Paint" then paint elseif part.Name == "Accent" then accent else nil
		if like and part:IsA("BasePart") then
			part.Color, part.Material, part.Reflectance = like.Color, like.Material, like.Reflectance
		end
	end
end

-- Dresses a model cloned from the templates. Calling it again with a changed style is fine.
function StyleConfig.apply(model: Model, id: string, style: Style?)
	local s: Style = style or {}
	local body = model:FindFirstChild("Body")
	local tint = choice("tint", s.tint)
	local paints = { Paint = color(s.paint), Accent = color(s.accent), Glass = tint and tint.color }
	for _, item in if body then body:GetChildren() else {} do
		if item:IsA("BasePart") and (item.Name == "Paint" or item.Name == "Accent" or item.Name == "Glass") then
			-- remember how it left the factory, so every part of a style can be taken off again
			if not item:GetAttribute("Factory") then
				item:SetAttribute("Factory", item.Color)
				item:SetAttribute("FactoryClear", item.Transparency)
			end
			item.Color = paints[item.Name] or item:GetAttribute("Factory") :: Color3
			if item.Name == "Glass" then
				item.Transparency = if tint then tint.clear else item:GetAttribute("FactoryClear") :: number
			else
				item.Material = Enum.Material.SmoothPlastic
				if item.Name == "Paint" then
					noteWrap(item, s)
				end
			end
		end
	end
	local wheels = choice("wheels", s.wheels)
	fitWheels(model, id, if wheels then wheels.name else VehicleGeometry[id].rim)
	local rim = color(s.rim)
	local wheelModels = model:FindFirstChild("Wheels")
	for _, wheel in if wheelModels then wheelModels:GetChildren() else {} do
		local part = wheel:FindFirstChild("Rim")
		if part and part:IsA("BasePart") then
			if not part:GetAttribute("Factory") then
				part:SetAttribute("Factory", part.Color)
			end
			part.Color = rim or part:GetAttribute("Factory") :: Color3
		end
	end
	for _, key in { "glowStyle", "smoke", "flame", "marks" } do -- moving things: CarEffects reads these
		model:SetAttribute(key, if choice(key, s[key]) then s[key] else nil)
	end
	local moves = choice("glowStyle", s.glowStyle)
	fitGlow(
		model,
		id,
		if moves and moves.colors then moves.colors[1] elseif moves then color(s.glow) or StyleConfig.GlowColors[1] else color(s.glow),
		if moves then s.glowStyle :: number else 0
	)
	local function kits()
		for _, key in { "spoiler", "bumper", "skirts", "topper" } do
			fitKit(model, id, key, if StyleConfig.has(id, key) then choice(key, s[key]) else nil)
		end
		model:SetAttribute("Look", (model:GetAttribute("Look") :: number? or 0) + 1) -- tells clients to look again
	end
	local templates = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("Parts")
	local wanted = s.spoiler or s.bumper or s.skirts or s.topper
	if wanted and templates and not templates:GetAttribute("Kits") then
		-- the server has only just started and is still making these shapes
		task.spawn(function()
			templates:GetAttributeChangedSignal("Kits"):Wait()
			if model.Parent then
				kits()
			end
		end)
	else
		kits()
	end
end

return StyleConfig
