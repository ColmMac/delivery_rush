--!strict
--[[
	Every sound, loudest-needed first. The files are in assets/audio (made by tools/audio/synth.py).
	Roblox only plays uploaded audio:  python3 tools/audio/upload.py  uploads them all and fills in the ids here.
	Until a sound has an id, `fallback` plays one bundled with the Roblox client, or nothing.

	group: World (cars, weather), Interface, Music. Each has its own volume in Audio.luau.
	vary:  random pitch change each time, so repeated sounds do not grate.
]]
export type SoundDef = { id: number, file: string, group: string, fallback: string?, volume: number, looped: boolean?, speed: number?, vary: number? }

local PING, CLICK = "rbxasset://sounds/electronicpingshort.wav", "rbxasset://sounds/clickfast.wav"
local WIN, BASS = "rbxasset://sounds/victory.wav", "rbxasset://sounds/bass.wav"

local Sounds: { [string]: SoundDef } = {
	-- engines: a low and a high recording, crossfaded and pitched by the revs
	SmallLow = { id = 0, file = "engine_small_low", group = "World", volume = 0.5, looped = true },
	SmallHigh = { id = 0, file = "engine_small_high", group = "World", volume = 0.5, looped = true },
	BigLow = { id = 0, file = "engine_big_low", group = "World", volume = 0.55, looped = true },
	BigHigh = { id = 0, file = "engine_big_high", group = "World", volume = 0.5, looped = true },
	Electric = { id = 0, file = "engine_electric", group = "World", volume = 0.4, looped = true },

	-- driving
	Skid = { id = 0, file = "skid_loop", group = "World", volume = 0.45, looped = true },
	Wind = { id = 0, file = "wind_loop", group = "World", volume = 0.35, looped = true },
	Nitro = { id = 0, file = "nitro_loop", group = "World", volume = 0.4, looped = true },
	NitroStart = { id = 0, file = "nitro_start", group = "World", volume = 0.6, vary = 0.05 },
	Shift = { id = 0, file = "gear_shift", group = "World", volume = 0.35, vary = 0.08 },
	Bump = { id = 0, file = "crash_light", group = "World", fallback = BASS, volume = 0.6, vary = 0.12 },
	Crash = { id = 0, file = "crash_heavy", group = "World", fallback = BASS, volume = 0.75, vary = 0.08 },
	Gunshot = { id = 0, file = "crash_light", group = "World", fallback = BASS, volume = 0.5, speed = 2.4, vary = 0.06 }, -- opening cutscene only
	Landing = { id = 0, file = "landing", group = "World", volume = 0.6, vary = 0.1 },
	Whoosh = { id = 0, file = "whoosh", group = "World", volume = 0.6, vary = 0.12 },
	Horn = { id = 0, file = "horn", group = "World", volume = 0.6 },
	HornBig = { id = 0, file = "horn_big", group = "World", volume = 0.7 },
	HornTruck = { id = 0, file = "horn_truck", group = "World", volume = 0.7 },
	HornTune = { id = 0, file = "horn_tune", group = "World", volume = 0.6 },
	HornDuck = { id = 0, file = "horn_duck", group = "World", volume = 0.7 },
	HornTrain = { id = 0, file = "horn_train", group = "World", volume = 0.7 },
	Door = { id = 0, file = "door", group = "World", volume = 0.6, vary = 0.08 },
	City = { id = 0, file = "city_ambience", group = "World", volume = 0.3, looped = true },
	Rain = { id = 0, file = "rain_loop", group = "World", volume = 0.45, looped = true },

	-- rewards
	Pickup = { id = 0, file = "pickup", group = "Interface", fallback = PING, volume = 0.6, speed = 1 },
	Complete = { id = 0, file = "complete", group = "Interface", fallback = WIN, volume = 0.6 },
	Perfect = { id = 0, file = "perfect", group = "Interface", fallback = PING, volume = 0.6 },
	Late = { id = 0, file = "late", group = "Interface", fallback = BASS, volume = 0.5 },
	Coin = { id = 0, file = "coin", group = "Interface", fallback = CLICK, volume = 0.5 },
	Purchase = { id = 0, file = "purchase", group = "Interface", fallback = PING, volume = 0.6 },
	LevelUp = { id = 0, file = "level_up", group = "Interface", fallback = WIN, volume = 0.7 },
	Fanfare = { id = 0, file = "fanfare", group = "Interface", fallback = WIN, volume = 0.7 },
	StepDone = { id = 0, file = "step_done", group = "Interface", fallback = PING, volume = 0.6 },
	Streak = { id = 0, file = "streak", group = "Interface", fallback = PING, volume = 0.5 },
	Event = { id = 0, file = "event", group = "Interface", fallback = PING, volume = 0.6 },
	Alarm = { id = 0, file = "alarm", group = "Interface", fallback = BASS, volume = 0.6 },

	-- interface
	Click = { id = 0, file = "click", group = "Interface", fallback = CLICK, volume = 0.5, vary = 0.04 },
	Tick = { id = 0, file = "tick", group = "Interface", fallback = CLICK, volume = 0.5 },
	Notify = { id = 0, file = "notify", group = "Interface", fallback = PING, volume = 0.45 },

	-- music
	Cruise1 = { id = 0, file = "music_cruise_1", group = "Music", volume = 0.5, looped = true },
	Cruise2 = { id = 0, file = "music_cruise_2", group = "Music", volume = 0.5, looped = true },
	Chase = { id = 0, file = "music_chase", group = "Music", volume = 0.6, looped = true },
}
return Sounds
