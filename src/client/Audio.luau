--!strict
-- Plays everything in SoundConfig through three groups, so each can be balanced on its own. The player sets how loud
-- each one is, and all of them together, in the settings.
local SoundService = game:GetService("SoundService")
local SoundConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").SoundConfig)
local Settings = require(script.Parent.Settings)

local Audio = {}
local VOLUME = { World = 0.8, Interface = 0.7, Music = 0.45 }
local groups: { [string]: SoundGroup } = {}
local sounds: { [string]: Sound } = {}

local function soundId(def: SoundConfig.SoundDef): string
	return if def.id > 0 then `rbxassetid://{def.id}` else def.fallback or ""
end

function Audio.group(name: string): SoundGroup
	local group = groups[name]
	if not group then
		group = Instance.new("SoundGroup")
		group.Name = name
		group.Parent = SoundService
		groups[name] = group
		local function apply()
			group.Volume = VOLUME[name] * Settings.get(name) / 100 * Settings.get("volume") / 100
		end
		Settings.on(name, apply)
		Settings.on("volume", apply)
	end
	return group
end

function Audio.create(name: string, parent: Instance): Sound
	local def = SoundConfig[name]
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = soundId(def)
	sound.Volume = def.volume
	sound.Looped = def.looped == true
	sound.PlaybackSpeed = def.speed or 1
	sound.SoundGroup = Audio.group(def.group)
	sound.Parent = parent
	return sound
end

local function start(sound: Sound, name: string, volume: number?, speed: number?)
	if sound.SoundId == "" then
		return
	end
	local def = SoundConfig[name]
	local vary = def.vary or 0
	sound.Volume = def.volume * (volume or 1)
	sound.PlaybackSpeed = (def.speed or 1) * (speed or 1) * (1 + vary * (math.random() * 2 - 1))
	sound:Play()
	if def.id == 0 and def.tune then
		local turn = os.clock() -- a new honk stops the notes of the last one
		sound:SetAttribute("Turn", turn)
		for _, note in def.tune do
			task.delay(note[1], function()
				if sound.Parent and sound:GetAttribute("Turn") == turn then
					sound.PlaybackSpeed = note[2] * (speed or 1)
					sound:Play()
				end
			end)
		end
	end
end

-- volume and speed multiply the values in SoundConfig
function Audio.play(name: string, volume: number?, speed: number?)
	local sound = sounds[name]
	if sound then
		start(sound, name, volume, speed)
	end
end

-- The same, but coming from a place in the world. The Sound is made once per part and reused.
function Audio.playAt(name: string, part: BasePart, volume: number?, speed: number?)
	local sound = part:FindFirstChild(name) :: Sound?
	if not sound then
		sound = Audio.create(name, part);
		(sound :: Sound).RollOffMinDistance = 16
		(sound :: Sound).RollOffMaxDistance = 260
	end
	start(sound :: Sound, name, volume, speed)
end

-- The town is quieter after dark: 0 is day, 1 is night
local city: Sound? = nil
function Audio.setNight(dark: number)
	if city then
		city.Volume = SoundConfig.City.volume * (1 - 0.6 * dark)
	end
end

function Audio.start()
	for name, def in SoundConfig do
		if not def.looped then
			sounds[name] = Audio.create(name, SoundService)
		end
	end
	local hum = Audio.create("City", SoundService)
	if hum.SoundId ~= "" then
		hum:Play()
	end
	city = hum
end

return Audio
