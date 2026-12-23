--!strict
-- Stands real car models on the city's "CarSpot" markers: driveways, kerbs and car parks.
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StreetCars = require(Shared.StreetCars)
local StyleConfig = require(Shared.StyleConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleGeometry = require(Shared.VehicleGeometry)
local VehicleTemplates = require(Shared.VehicleTemplates)

local ParkedCars = {}

local under = RaycastParams.new()
under.FilterType = Enum.RaycastFilterType.Exclude

local function stand(spot: BasePart, number: number)
	local wanted = spot:GetAttribute("Car") :: string
	local id, style = wanted, {} :: { [string]: string | number }
	if not VehicleConfig.ById[wanted] then
		local seed = math.floor(spot.Position.X * 7 + spot.Position.Z * 13)
		if wanted == "ParkedCab" then
			id, style = StreetCars.cab(seed)
		else
			id, style = StreetCars.pick(seed, wanted == "ParkedVan")
		end
	end
	local model = VehicleTemplates.clone(id)
	StyleConfig.apply(model, id, style)
	for _, name in { "Seat", "Chassis" } do -- nobody drives these; the marker is the collider
		local part = model:FindFirstChild(name)
		if part then
			part:Destroy()
		end
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, false, false, false
		end
	end
	local g = VehicleGeometry[id]
	local ground = spot.CFrame * CFrame.new(0, -2.5, 0)
	-- driveways and car parks differ a little in height: rest the wheels on whatever is really there
	local hit = Workspace:Raycast(ground.Position + Vector3.new(0, 1.5, 0), Vector3.new(0, -3, 0), under)
	if hit then
		ground += Vector3.new(0, hit.Position.Y - ground.Y, 0)
	end
	model.WorldPivot = CFrame.identity
	model:PivotTo(ground)
	spot.Size = Vector3.new(g.width - 0.4, 4.6, g.length - 0.4)
	spot.CFrame = ground * CFrame.new(0, 2.5, (g.front + g.back) / 2)
	-- so clients can pair the two up and let the car be pushed (ParkedBodies)
	spot:SetAttribute("Number", number)
	spot:SetAttribute("Vehicle", id)
	model.Name = `Parked{number}`
	model.Parent = spot.Parent
end

function ParkedCars.start()
	local folder = Workspace:WaitForChild("City"):FindFirstChild("Cars")
	if not folder then
		return
	end
	under.FilterDescendantsInstances = { folder }
	task.spawn(function()
		for i, spot in folder:GetChildren() do
			if spot:IsA("BasePart") then
				stand(spot, i)
				if i % 4 == 0 then
					task.wait()
				end
			end
		end
	end)
end

return ParkedCars
