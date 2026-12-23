--!strict
-- Lets the player shove parked cars. The server stands them on "CarSpot" markers (ParkedCars); this swaps the
-- marker's immovable box for a real body while the player is close, and puts the car back when they have left.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Bodies = require(script.Parent.Bodies)

local ParkedBodies = {}
local NEAR, FAR = 55, 280

type Parked = { spot: BasePart, model: Model, id: string, stand: CFrame, body: Bodies.Body?, moved: boolean, asleep: boolean }
local parked: { [Instance]: Parked } = {}

local function find(folder: Instance, spot: Instance)
	local id = spot:GetAttribute("Vehicle")
	local model = folder:FindFirstChild(`Parked{spot:GetAttribute("Number")}`)
	if
		spot:IsA("BasePart")
		and type(id) == "string"
		and model
		and model:IsA("Model")
		and not parked[spot]
		and (model:GetPivot().Position - spot.Position).Magnitude < 12
	then -- close: its parts have arrived
		parked[spot] = { spot = spot, model = model, id = id, stand = model:GetPivot(), body = nil, moved = false, asleep = false }
	end
end

local function update(car: Parked, chassis: BasePart?, dt: number)
	local away = if chassis then (chassis.Position - car.stand.Position).Magnitude else math.huge
	local body = car.body
	if not body then
		if away < NEAR then
			body = Bodies.create(car.id)
			car.body = body
			car.spot.CanCollide = false
			Bodies.carry(body :: Bodies.Body, car.stand, Vector3.zero)
		end
		return
	end
	if body.free then
		if not car.asleep then
			car.model:PivotTo(Bodies.pose(body, dt))
			car.asleep = os.clock() - body.freeAt > 1 and Bodies.resting(body)
		elseif not Bodies.resting(body) then
			car.asleep = false
		end
		if away < FAR and body.hull.Position.Y > -20 then
			return
		end
		car.model:PivotTo(car.stand)
	elseif away < NEAR + 10 then
		Bodies.carry(body, car.stand, Vector3.zero)
		return
	end
	-- nobody near: an ordinary parked car again
	body.hull:Destroy()
	car.body, car.asleep = nil, false
	car.spot.CanCollide = true
end

function ParkedBodies.start()
	task.spawn(function()
		local folder = Workspace:WaitForChild("City"):WaitForChild("Cars", 30)
		if not folder then
			return
		end
		local scan = 1
		RunService.PreSimulation:Connect(function(dt)
			scan += dt
			if scan > 1 then -- cars arrive as the town streams in
				scan = 0
				for _, item in folder:GetChildren() do
					find(folder, item)
				end
				for spot, car in parked do
					if not spot.Parent or not car.model.Parent then
						if car.body then
							car.body.hull:Destroy()
						end
						parked[spot] = nil
					end
				end
			end
			local ride = DriveController.ride
			local chassis = if ride and not ride.chassis.Anchored then ride.chassis else nil
			for _, car in parked do
				if car.body or chassis then
					update(car, chassis, dt)
				end
			end
		end)
	end)
end

return ParkedBodies
