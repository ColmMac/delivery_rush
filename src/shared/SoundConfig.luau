--!strict
--[[
	Every sound, loudest-needed first. The files are in assets/audio (made by tools/audio/synth.py).
	Roblox only plays uploaded audio:  python3 tools/audio/upload.py  uploads them all and fills in the ids here.
	Until a sound has an id, `fallback` plays instead: one bundled with the Roblox client, or from the two libraries Roblox
	licenses for every game (Pro Sound Effects and APM). Without either it is silent.
	`tune` plays a fallback as notes: seconds from the start, then pitch.

	group: World (cars, weather), Interface, Music. Each has its own volume in Audio.luau.
	vary:  random pitch change each time, so repeated sounds do not grate.
]]
export type SoundDef = {
	id: number,
	file: string,
	group: string,
	fallback: string?,
	volume: number,
	looped: boolean?,
	speed: number?,
	vary: number?,
	tune: { { number } }?,
}

local PING, CLICK = "rbxasset://sounds/electronicpingshort.wav", "rbxasset://sounds/clickfast.wav"
local WIN, BASS = "rbxasset://sounds/victory.wav", "rbxasset://sounds/bass.wav"
local TUNE = { { 0.16, 1 }, { 0.32, 1 }, { 0.48, 1.335 }, { 0.82, 1.68 }, { 1.02, 2 } } -- after a first note at 0

local Sounds: { [string]: SoundDef } = {
	-- engines: a low and a high recording, crossfaded and pitched by the revs
	SmallLow = { id = 84871927537780, file = "engine_small_low", group = "World", volume = 0.5, looped = true },
	SmallHigh = { id = 81534478095338, file = "engine_small_high", group = "World", volume = 0.5, looped = true },
	BigLow = { id = 75271453469028, file = "engine_big_low", group = "World", volume = 0.55, looped = true },
	BigHigh = { id = 73155589469791, file = "engine_big_high", group = "World", volume = 0.5, looped = true },
	Electric = { id = 85673943088210, file = "engine_electric", group = "World", volume = 0.4, looped = true },

	-- driving
	Skid = { id = 102213244288818, file = "skid_loop", group = "World", volume = 0.45, looped = true },
	Wind = { id = 131876239433166, file = "wind_loop", group = "World", volume = 0.35, looped = true },
	Nitro = { id = 100789424340054, file = "nitro_loop", group = "World", volume = 0.4, looped = true },
	NitroStart = { id = 87468280670021, file = "nitro_start", group = "World", volume = 0.6, vary = 0.05 },
	Shift = { id = 71913692162183, file = "gear_shift", group = "World", volume = 0.35, vary = 0.08 },
	Bump = { id = 89842286197820, file = "crash_light", group = "World", fallback = BASS, volume = 0.6, vary = 0.12 },
	Crash = { id = 78401655206682, file = "crash_heavy", group = "World", fallback = BASS, volume = 0.75, vary = 0.08 },
	-- the heavy crash again, slowed down until it is a bang; it plays together with the crash itself (World/Blast)
	Explosion = { id = 78401655206682, file = "crash_heavy", group = "World", fallback = BASS, volume = 1, speed = 0.55, vary = 0.06 },
	Gunshot = { id = 89842286197820, file = "crash_light", group = "World", fallback = BASS, volume = 0.5, speed = 2.4, vary = 0.06 }, -- opening cutscene only
	Landing = { id = 73077622278332, file = "landing", group = "World", volume = 0.6, vary = 0.1 },
	Whoosh = { id = 126760155370223, file = "whoosh", group = "World", volume = 0.6, vary = 0.12 },
	Horn = { id = 124779275227593, file = "horn", group = "World", fallback = "rbxassetid://9114402619", volume = 0.6 },
	HornBig = { id = 87599998997500, file = "horn_big", group = "World", volume = 0.7 },
	HornTruck = { id = 103154841483383, file = "horn_truck", group = "World", fallback = "rbxassetid://9112974505", volume = 0.7 },
	HornTune = { id = 128567951419643, file = "horn_tune", group = "World", fallback = "rbxassetid://9112974746", volume = 0.6, tune = TUNE },
	HornDuck = { id = 75284801367768, file = "horn_duck", group = "World", fallback = "rbxassetid://1845384542", volume = 0.7 },
	HornTrain = { id = 90772439460635, file = "horn_train", group = "World", fallback = "rbxassetid://9120249206", volume = 0.7 },
	Door = { id = 99953836301713, file = "door", group = "World", volume = 0.6, vary = 0.08 },
	City = { id = 138917879564981, file = "city_ambience", group = "World", volume = 0.3, looped = true },
	Rain = { id = 102248980219709, file = "rain_loop", group = "World", volume = 0.45, looped = true },

	-- rewards
	Pickup = { id = 80850202372717, file = "pickup", group = "Interface", fallback = PING, volume = 0.6, speed = 1 },
	Complete = { id = 112033162450845, file = "complete", group = "Interface", fallback = WIN, volume = 0.6 },
	Perfect = { id = 80839409892331, file = "perfect", group = "Interface", fallback = PING, volume = 0.6 },
	Late = { id = 104843801361412, file = "late", group = "Interface", fallback = BASS, volume = 0.5 },
	Coin = { id = 122431460561935, file = "coin", group = "Interface", fallback = CLICK, volume = 0.5 },
	Purchase = { id = 79766529653336, file = "purchase", group = "Interface", fallback = PING, volume = 0.6 },
	LevelUp = { id = 104322542420975, file = "level_up", group = "Interface", fallback = WIN, volume = 0.7 },
	Fanfare = { id = 84823612751010, file = "fanfare", group = "Interface", fallback = WIN, volume = 0.7 },
	StepDone = { id = 114099614264201, file = "step_done", group = "Interface", fallback = PING, volume = 0.6 },
	Streak = { id = 133349265950525, file = "streak", group = "Interface", fallback = PING, volume = 0.5 },
	Event = { id = 89874746921626, file = "event", group = "Interface", fallback = PING, volume = 0.6 },
	Alarm = { id = 123873386024142, file = "alarm", group = "Interface", fallback = BASS, volume = 0.6 },

	-- interface
	Click = { id = 131441014542015, file = "click", group = "Interface", fallback = CLICK, volume = 0.5, vary = 0.04 },
	Tick = { id = 128078223120350, file = "tick", group = "Interface", fallback = CLICK, volume = 0.5 },
	Notify = { id = 114931457129701, file = "notify", group = "Interface", fallback = PING, volume = 0.45 },

	-- music
	Cruise1 = { id = 73108505509523, file = "music_cruise_1", group = "Music", volume = 0.5, looped = true },
	Cruise2 = { id = 97785407890345, file = "music_cruise_2", group = "Music", volume = 0.5, looped = true },
	Chase = { id = 98731735693024, file = "music_chase", group = "Music", volume = 0.6, looped = true },
}
return Sounds
