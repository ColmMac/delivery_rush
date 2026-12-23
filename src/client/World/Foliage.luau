--!strict
-- Thins out trees and hedges the camera is inside of, so they never hide the car.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Foliage = {}
local CELL, FADED = 32, 0.82

local cells: { [string]: { BasePart } } = {}
local keys: { [Instance]: string } = {}
local faded: { [BasePart]: boolean } = {}

local function add(part: Instance)
	if part:IsA("BasePart") and not keys[part] and math.max(part.Size.X, part.Size.Y) > 3.5 then
		local key = `{part.Position.X // CELL},{part.Position.Z // CELL}`
		keys[part] = key
		cells[key] = cells[key] or {}
		table.insert(cells[key], part)
	end
end

local function remove(part: Instance)
	local key = keys[part]
	local index = key and table.find(cells[key], part :: any)
	if index then
		table.remove(cells[key], index)
	end
	keys[part] = nil
	faded[part :: any] = nil
end

-- How far the camera is from a leafy ball filling the part; below 0 is inside it
local function gap(part: BasePart, eye: Vector3): number
	local p, half = part.CFrame:PointToObjectSpace(eye), part.Size / 2
	return (Vector3.new(p.X / half.X, p.Y / half.Y, p.Z / half.Z).Magnitude - 1) * math.min(half.X, half.Y, half.Z)
end

function Foliage.start()
	task.spawn(function()
		local plants = Workspace:WaitForChild("City"):WaitForChild("Plants")
		plants.DescendantAdded:Connect(add)
		plants.DescendantRemoving:Connect(remove)
		for i, part in plants:GetDescendants() do
			add(part)
			if i % 500 == 0 then
				task.wait()
			end
		end
		RunService.Heartbeat:Connect(function()
			local camera = Workspace.CurrentCamera
			if not camera then
				return
			end
			local eye = camera.CFrame.Position
			local near: { [BasePart]: boolean } = {}
			local cx, cz = eye.X // CELL, eye.Z // CELL
			for x = cx - 1, cx + 1 do
				for z = cz - 1, cz + 1 do
					for _, part in cells[`{x},{z}`] or {} do
						if (part.Position - eye).Magnitude < 22 and gap(part, eye) < 2.5 then
							near[part] = true
						end
					end
				end
			end
			for part in near do
				if not faded[part] then
					faded[part] = true
					part.LocalTransparencyModifier = FADED
				end
			end
			for part in faded do
				if not near[part] then
					faded[part] = nil
					part.LocalTransparencyModifier = 0
				end
			end
		end)
	end)
end

return Foliage
