--!strict
-- Draws raider cars from the server's 10 Hz positions, smoothly interpolated, and shoves you when they ram.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local DriveController = require(script.Parent.Parent.Drive.DriveController)

local Raiders = {}

type Car = { model: Model, from: CFrame, to: CFrame, at: number, userId: number, lastRam: number }
local cars: { [string]: Car } = {}
local folder: Folder

local function build(): Model
	local template = ReplicatedStorage:WaitForChild("Assets").Vehicles.SportsSedan
	local model = template:Clone() :: Model
	model.Name = "Raider"
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, false, false, false
			if item:GetAttribute("Paint") then
				item.Color = Color3.fromRGB(34, 34, 40)
			elseif item.Name == "Headlight" then
				item.Color = Color3.fromRGB(255, 60, 48)
			end
		end
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(40, 40)
	gui.StudsOffset = Vector3.new(0, 6, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = model.PrimaryPart
	local face = Instance.new("TextLabel")
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundTransparency = 1
	face.TextScaled = true
	face.Text = "😈"
	face.Parent = gui
	gui.Parent = model
	model.Parent = folder
	return model
end

function Raiders.mine(): { Vector3 }
	local out = {}
	for _, car in cars do
		if car.userId == Players.LocalPlayer.UserId then
			table.insert(out, car.to.Position)
		end
	end
	return out
end

local function ram(car: Car, position: Vector3)
	local ride = DriveController.ride
	if not ride or car.userId ~= Players.LocalPlayer.UserId or ride.chassis.Anchored then
		return
	end
	local away = ride.chassis.Position - position
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 9 and away.Magnitude > 0.1 and os.clock() - car.lastRam > 1.1 then
		car.lastRam = os.clock()
		ride.chassis:ApplyImpulse(away.Unit * ride.chassis.AssemblyMass * 16)
	end
end

function Raiders.start()
	folder = Instance.new("Folder")
	folder.Name = "Raiders"
	folder.Parent = Workspace
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Raiders") :: UnreliableRemoteEvent
	remote.OnClientEvent:Connect(function(userId: number, list: { { number } })
		for i = 1, 3 do
			local id = `{userId}:{i}`
			local data, car = list[i], cars[id]
			if data then
				local cf = CFrame.new(data[1], 0, data[2]) * CFrame.Angles(0, data[3], 0)
				if not car then
					cars[id] = { model = build(), from = cf, to = cf, at = os.clock(), userId = userId, lastRam = 0 }
				else
					car.from = car.model:GetPivot()
					car.to = cf
					car.at = os.clock()
				end
			elseif car then
				car.model:Destroy()
				cars[id] = nil
			end
		end
	end)
	RunService.PreRender:Connect(function()
		for id, car in cars do
			local age = os.clock() - car.at
			if age > 3 then -- the "gone" packet was dropped
				car.model:Destroy()
				cars[id] = nil
			else
				local cf = car.from:Lerp(car.to, math.min(age / 0.12, 1.4))
				car.model:PivotTo(cf)
				ram(car, cf.Position)
			end
		end
	end)
end

return Raiders
