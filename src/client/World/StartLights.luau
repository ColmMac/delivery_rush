--!strict
-- The five lamps over the start line: they come on red one after another, and turn green when the race starts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local EventConfig = require(ReplicatedStorage:WaitForChild("Shared").EventConfig)
local Audio = require(script.Parent.Parent.Audio)
local Store = require(script.Parent.Parent.Store)
local CityModels = require(script.Parent.CityModels)

local StartLights = {}
local LAMPS = 5
local GREEN_FOR = 4 -- seconds
local RED, GREEN = Color3.fromRGB(255, 50, 44), Color3.fromRGB(40, 255, 130) -- as on the traffic lights

type Lamp = { part: BasePart, dark: Color3, showing: Color3? }

function StartLights.start()
	local gantry: Model? = nil
	local lamps: { [number]: Lamp } = {}
	CityModels.each("StartGantry", function(model)
		gantry, lamps = model, {}
	end)
	task.spawn(function()
		while true do
			local field, model = Store.get("RaceField"), gantry
			local startsAt = if field then field.startsAt else nil
			local left = if startsAt then startsAt - Workspace:GetServerTimeNow() else math.huge
			if model and model.Parent then
				-- all of them on for the last moment
				local lit = if left < -GREEN_FOR or left > EventConfig.Town.Race.countdown
					then 0
					elseif left <= 0 then LAMPS
					else math.min(LAMPS, math.floor((EventConfig.Town.Race.countdown - left) / (EventConfig.Town.Race.countdown - 0.4) * LAMPS) + 1)
				for i = 1, LAMPS do
					local lamp = lamps[i]
					if not lamp then
						local part = model:FindFirstChild(`StartLight{i}`) -- streams in after its model
						if not part or not part:IsA("BasePart") then
							continue
						end
						lamp = { part = part, dark = part.Color, showing = nil }
						lamps[i] = lamp
					end
					local want = if i > lit then nil elseif left <= 0 then GREEN else RED
					if want ~= lamp.showing then
						lamp.showing = want
						lamp.part.Material = if want then Enum.Material.Neon else Enum.Material.SmoothPlastic
						lamp.part.Color = want or lamp.dark
						if want == RED and Store.get("Race") then
							Audio.play("Tick", 0.6, 0.7)
						end
					end
				end
			end
			task.wait(if left < 6 and left > -5 then 0.03 else 0.5)
		end
	end)
end

return StartLights
