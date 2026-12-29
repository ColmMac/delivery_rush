--!strict
--[[
	A speedway race from behind our own wheel: held on the grid until the green light, how far round we are, and the finish.
	Crossing the line for the last time cuts to a camera in the grandstand. It films the car coming past from the front,
	on its right, through a long lens and in slow motion, while the car drives itself. The server judges the race
	(RaceService); nothing here counts.
]]
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local RaceTrack = require(Shared.RaceTrack)
local VehicleGeometry = require(Shared.VehicleGeometry)

local DriveController = require(script.Parent.DriveController)
local Input = require(script.Parent.Input)
local Racers = require(script.Parent.Parent.World.Racers)
local Store = require(script.Parent.Parent.Store)

local RaceRun = {}
RaceRun.placed = false -- our car is on the grid, or was
RaceRun.s, RaceRun.side = 0, 0 -- how far round, as in RaceTrack
RaceRun.wrong = 0 -- seconds going the wrong way
RaceRun.filming = false

local FINISH = EventConfig.Town.Race.laps * RaceTrack.Length
local EYE = Vector3.new(214, 11, -1521) -- in the front row of the stand after the line, on the outside of the track
local SHOW = 34 -- studs per second that the car comes past with
local FRAME = { 27, 15.5 } -- studs of height that fill the picture, at first and in the end
local ZOOM = 3.6 -- seconds from one to the other
local CONFIRM = 3 -- seconds the server has to agree that this was the finish

local aim, began, lane = Vector3.zero, 0, 0
local denied = false
local lens: DepthOfFieldEffect? = nil

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- On the grid: nobody goes before the green light
local function wait_(): Input.Reading
	return { throttle = math.clamp(-DriveController.telemetry.forwardSpeed / 6, -1, 1), steer = 0, handbrake = false, nitro = false, analog = false }
end

-- After the finish the car keeps to its side of the track by itself
local function cruise(): Input.Reading
	local ride = DriveController.ride
	local speed, steer = DriveController.telemetry.forwardSpeed, 0
	if ride then
		local cf = ride.chassis.CFrame
		local x, z = RaceTrack.at(RaceRun.s + 16 + math.abs(speed) * 0.5, lane)
		local to = cf:PointToObjectSpace(Vector3.new(x, cf.Y, z))
		steer = math.clamp(math.atan2(to.X, -to.Z) * 2.2, -1, 1)
	end
	return { throttle = math.clamp((SHOW - speed) / 10, -1, 1), steer = steer, handbrake = false, nitro = false, analog = true }
end

local function film()
	local ride = DriveController.ride
	if RaceRun.filming or not ride then
		return
	end
	RaceRun.filming, began = true, os.clock()
	aim, lane = ride.chassis.Position, math.clamp(RaceRun.side, -14, 14)
	Racers.film(SHOW, lane)
	local effect = Instance.new("DepthOfFieldEffect")
	effect.Name = "FinishLens"
	effect.InFocusRadius, effect.NearIntensity, effect.FarIntensity = 26, 0.7, 0.22
	effect.Parent = Lighting
	lens = effect
	Store.set("Finish", true)
end

local function cut()
	if RaceRun.filming then
		RaceRun.filming, Racers.show = false, nil
		Store.set("Finish", false)
	end
	if lens then
		lens:Destroy()
		lens = nil
	end
end

local function follow(dt: number)
	local me, ride = Store.get("Race"), DriveController.ride
	if not me then
		RaceRun.placed, RaceRun.wrong, denied, Racers.s = false, 0, false, nil
		if DriveController.pilot == cruise or DriveController.pilot == wait_ then -- film mode has a pilot of its own
			DriveController.pilot = nil
		end
		cut()
		return
	end
	local over = RaceRun.filming or me.stage == "Done" or me.stage == "Back"
	DriveController.pilot = if over then cruise elseif not me.startsAt or now() < me.startsAt then wait_ else nil
	if not ride or ride.chassis.Anchored then
		return
	end
	local p = ride.chassis.Position
	if not RaceRun.placed then
		local s, side = RaceTrack.slot(me.me, VehicleGeometry[ride.id].length)
		local x, z = RaceTrack.at(s, side)
		if (Vector2.new(p.X, p.Z) - Vector2.new(x, z)).Magnitude < 40 then
			RaceRun.placed, RaceRun.s, RaceRun.side = true, s, side
		end
		return
	end
	local s, side = RaceTrack.near(p.X, p.Z, RaceRun.s)
	local gained = s - RaceRun.s
	RaceRun.s, RaceRun.side, Racers.s = s, side, s
	RaceRun.wrong = if gained < -10 * dt and gained > -60 then RaceRun.wrong + dt else 0
	local result = Store.get("RaceResult")
	if RaceRun.filming then
		if ride.chassis.AssemblyLinearVelocity.Magnitude > SHOW then
			DriveController.ease(SHOW, dt)
		end
		if me.stage == "Race" and os.clock() - began > CONFIRM then
			denied = true
			cut()
		end
	elseif (s >= FINISH and me.stage == "Race" and not denied) or (me.stage == "Done" and result and not result.timeUp) then
		film()
	end
end

-- The operator is quick, but not perfect: a little behind the car, and never quite still
local function shoot(dt: number)
	local ride, camera = DriveController.ride, Workspace.CurrentCamera
	if not RaceRun.filming or not ride or not camera then
		return
	end
	local t = os.clock() - began
	local chassis = ride.chassis
	aim += chassis.AssemblyLinearVelocity * dt
	aim = aim:Lerp(chassis.Position + Vector3.new(0, 0.6, 0), 1 - math.exp(-5 * dt))
	local far = (aim - EYE).Magnitude
	local zoom = math.clamp(t / ZOOM, 0, 1)
	zoom = zoom * zoom * (3 - 2 * zoom)
	local tall = FRAME[1] + (FRAME[2] - FRAME[1]) * zoom
	local sway = Vector3.new(math.noise(t * 0.9, 3.3), math.noise(t * 1.1, 8.1), 0) * tall * 0.05
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(EYE, aim + sway)
	camera.FieldOfView = math.clamp(math.deg(2 * math.atan(tall / 2 / far)), 5, 60)
	if lens then
		lens.FocusDistance = far
	end
end

function RaceRun.start()
	RunService.PreSimulation:Connect(follow)
	RunService:BindToRenderStep("DeliveryRushFinish", Enum.RenderPriority.Camera.Value + 3, shoot)
end

return RaceRun
