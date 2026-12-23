--!strict
local SoundService = game:GetService("SoundService")
local SoundConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").SoundConfig)

local Audio = {}
local sounds: { [string]: Sound } = {}
local group = Instance.new("SoundGroup") -- everything the game plays, so one switch can mute it
group.Name = "Game"
group.Volume = 1
group.Parent = SoundService

local function soundId(def: SoundConfig.SoundDef): string
	return if def.id > 0 then `rbxassetid://{def.id}` else def.fallback
end

function Audio.create(name: string, parent: Instance): Sound
	local def = SoundConfig[name]
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = soundId(def)
	sound.Volume = def.volume
	sound.Looped = def.looped == true
	sound.PlaybackSpeed = def.speed or 1
	sound.SoundGroup = group
	sound.Parent = parent
	return sound
end

-- `strength` 0..1 scales the volume; `pitch` multiplies the speed
function Audio.play(name: string, strength: number?, pitch: number?)
	local sound = sounds[name]
	if sound and sound.SoundId ~= "" then
		local def = SoundConfig[name]
		sound.Volume = def.volume * (strength or 1)
		sound.PlaybackSpeed = (def.speed or 1) * (pitch or 1)
		sound:Play()
	end
end

-- Crossfades the street noise with crickets
function Audio.setNight(dark: number)
	local city, night = sounds.City, sounds.Night
	if city and night then
		city.Volume = SoundConfig.City.volume * (1 - 0.6 * dark)
		night.Volume = SoundConfig.Night.volume * dark
	end
end

function Audio.toggle(): boolean
	group.Volume = if group.Volume > 0 then 0 else 1
	return group.Volume > 0
end

function Audio.isOn(): boolean
	return group.Volume > 0
end

function Audio.start()
	for name, def in SoundConfig do
		if not def.looped then
			sounds[name] = Audio.create(name, SoundService)
		end
	end
	for _, name in { "City", "Night" } do
		local bed = Audio.create(name, SoundService)
		sounds[name] = bed
		if bed.SoundId ~= "" then
			bed:Play()
		end
	end
	Audio.setNight(0)
end

return Audio
