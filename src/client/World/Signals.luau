--!strict
-- Lights the lamps on the town's traffic lights. The timing is worked out from the server's clock (TrafficSignals).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TrafficSignals = require(ReplicatedStorage:WaitForChild("Shared").TrafficSignals)
local CityModels = require(script.Parent.CityModels)

local Signals = {}
local LIT = { Green = Color3.fromRGB(40, 255, 130), Amber = Color3.fromRGB(255, 176, 30), Red = Color3.fromRGB(255, 50, 44) }

type Lamp = { part: BasePart, dark: Color3 }
type Post = { model: Model, axis: string, lamps: { [string]: { Lamp } }, showing: string? }
local posts: { Post } = {}

local function show(post: Post, light: string)
	if post.showing == light then
		return
	end
	post.showing = light
	for name, lamps in post.lamps do
		for _, lamp in lamps do
			local on = name == light
			lamp.part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			lamp.part.Color = if on then LIT[name] else lamp.dark
		end
	end
end

function Signals.start()
	local function found(model: Model)
		local look = (model:GetAttribute("Base") :: CFrame).LookVector
		local post: Post =
			{ model = model, axis = if math.abs(look.Z) > math.abs(look.X) then "NS" else "EW", lamps = { Red = {}, Amber = {}, Green = {} }, showing = nil }
		local function add(part: Instance)
			local list = post.lamps[part.Name]
			if list and part:IsA("BasePart") then
				table.insert(list, { part = part, dark = part.Color })
				post.showing = nil
			end
		end
		model.ChildAdded:Connect(add)
		for _, part in model:GetChildren() do
			add(part)
		end
		table.insert(posts, post)
	end
	CityModels.each("Signal", found)
	CityModels.each("SignalCity", found)
	task.spawn(function()
		while true do
			local t = Workspace:GetServerTimeNow()
			for i = #posts, 1, -1 do
				if posts[i].model.Parent then
					show(posts[i], TrafficSignals.state(posts[i].axis, t))
				else
					table.remove(posts, i) -- streamed out
				end
			end
			task.wait(0.25)
		end
	end)
end

return Signals
