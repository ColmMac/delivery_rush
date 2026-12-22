--!strict
local SoundService = game:GetService("SoundService")
local SoundConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").SoundConfig)

local Audio = {}
local sounds: { [string]: Sound } = {}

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
	sound.Parent = parent
	return sound
end

function Audio.play(name: string)
	local sound = sounds[name]
	if sound and sound.SoundId ~= "" then
		sound:Play()
	end
end

function Audio.start()
	for name, def in SoundConfig do
		if not def.looped then
			sounds[name] = Audio.create(name, SoundService)
		end
	end
	local city = Audio.create("City", SoundService)
	if city.SoundId ~= "" then
		city:Play()
	end
end

return Audio
