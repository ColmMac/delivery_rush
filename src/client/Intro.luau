--!strict
--[[
	Opening cutscene: a courier races through town with a parcel on the roof and two raiders behind. A masked man
	leans out of the first one and shoots, and misses every time. The courier loses them at the last corner and drops the parcel outside the spot where the player starts.

	Runs only on this client with anchored copies of the real cars, so it costs the server nothing.
	Any key, tap or button skips it.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Parcels = require(Shared.Parcels)
local VehicleGeometry = require(Shared.VehicleGeometry)
local VehicleTemplates = require(Shared.VehicleTemplates)

local Audio = require(script.Parent.Audio)
local DriveController = require(script.Parent.Drive.DriveController)
local Gunman = require(script.Parent.World.Gunman)
local Net = require(script.Parent.Net)
local Store = require(script.Parent.Store)
local Kit = require(script.Parent.UI.Plate)

local Intro = {}
local gui: ScreenGui
local fade: Frame

local COURIER, RAIDER = "Hatchback", "SportsSedan"
local LENGTH = 16.8 -- seconds
local TURN = 10.5 -- when the courier reaches the last corner
local STOP = 12.8
local LEAN_OUT, LEAN_IN = 3.7, 7.6 -- when the gunman shows himself, and gives up
-- when he shoots, and where it hits the road: studs right of and behind the courier, always clear of the car
local SHOTS = { { 4.7, 5.6, 9 }, { 5.15, -5.4, 11 }, { 5.6, 6.2, 3 }, { 6.2, 5.8, 7 }, { 6.6, -5.6, 5 }, { 7, 6.4, -6 } }
local CORNER = 26 -- radius the cars cut corners by
local AD = 40 -- the longest to wait for an advert that Roblox shows before the game, seconds
local START = 230 -- the courier begins this far along, so the raiders have road behind it
local HOUSE = Vector3.new(182.3, 0, 251) -- kerb outside 18 Third Street, across from the spawn (tools/assets/city.py puts a house there)
-- left-hand lanes: east along the main street, south down Elm Avenue, then home
local ROUTE = { Vector3.new(-475, 0, -11), Vector3.new(251, 0, -11), Vector3.new(251, 0, 251), HOUSE }
local MISSED = { ROUTE[1], ROUTE[2], Vector3.new(251, 0, 470) } -- the raiders overshoot

type Path = { points: { Vector3 }, at: { number }, length: number }
type Actor = { model: Model, wheels: { { model: Model, rest: CFrame } }, radius: number, spin: number, last: number }

-- Polyline with rounded corners, measured by distance
local function buildPath(corners: { Vector3 }): Path
	local points = { corners[1] }
	for i = 2, #corners - 1 do
		local a, b, c = corners[i - 1], corners[i], corners[i + 1]
		local from, to = b + (a - b).Unit * CORNER, b + (c - b).Unit * CORNER
		for k = 0, 10 do
			local t = k / 10
			table.insert(points, from:Lerp(b, t):Lerp(b:Lerp(to, t), t))
		end
	end
	table.insert(points, corners[#corners])
	local at, length = { 0 }, 0
	for i = 2, #points do
		length += (points[i] - points[i - 1]).Magnitude
		at[i] = length
	end
	return { points = points, at = at, length = length }
end

local function sample(path: Path, s: number): Vector3
	s = math.clamp(s, 0, path.length)
	for i = 2, #path.points do
		if s <= path.at[i] then
			local span = path.at[i] - path.at[i - 1]
			return path.points[i - 1]:Lerp(path.points[i], if span > 0 then (s - path.at[i - 1]) / span else 0)
		end
	end
	return path.points[#path.points]
end

-- Car position `s` studs along, `side` studs right of the lane
local function pose(path: Path, s: number, side: number): CFrame
	local back, front = sample(path, math.min(s, path.length - 6) - 3), sample(path, math.min(s, path.length - 6) + 3)
	local here = sample(path, s)
	return CFrame.lookAt(here, here + (front - back)) * CFrame.new(side, 0, 0)
end

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function newActor(id: string, dark: boolean, parent: Instance): Actor
	local model = VehicleTemplates.clone(id)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, false, false, false
			if dark and item:GetAttribute("Paint") then
				item.Color = Color3.fromRGB(34, 34, 40)
			elseif dark and item.Name == "Headlight" then
				item.Color = Color3.fromRGB(255, 60, 48)
			end
		end
	end
	local wheels = {}
	local pivot = model:GetPivot()
	for _, wheel in (model:FindFirstChild("Wheels") :: Instance):GetChildren() do
		local tyre = wheel:FindFirstChild("Tyre")
		if wheel:IsA("Model") and tyre and tyre:IsA("BasePart") then
			wheel.PrimaryPart = nil
			wheel.WorldPivot = pivot.Rotation + tyre.Position
			table.insert(wheels, { model = wheel, rest = pivot:ToObjectSpace(wheel.WorldPivot) })
		end
	end
	model.Parent = parent
	return { model = model, wheels = wheels, radius = VehicleGeometry[id].wheel / 2, spin = 0, last = 0 }
end

local function place(actor: Actor, cf: CFrame, travelled: number)
	actor.spin += (travelled - actor.last) / actor.radius
	actor.last = travelled
	actor.model:PivotTo(cf)
	for _, wheel in actor.wheels do
		wheel.model:PivotTo(cf * wheel.rest * CFrame.Angles(-actor.spin, 0, 0))
	end
end

local function smoke(actor: Actor): ParticleEmitter
	local puff = Instance.new("ParticleEmitter")
	puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
	puff.Rate, puff.Lifetime, puff.Speed = 60, NumberRange.new(0.6, 1.1), NumberRange.new(2, 5)
	puff.SpreadAngle = Vector2.new(50, 50)
	puff.Size = NumberSequence.new(2.5, 8)
	puff.Transparency = NumberSequence.new(0.5, 1)
	puff.Enabled = false
	local tail = Instance.new("Attachment")
	tail.Parent = actor.model:FindFirstChildWhichIsA("BasePart", true)
	tail.WorldPosition = actor.model:GetPivot() * Vector3.new(0, 0.6, 5)
	puff.Parent = tail
	return puff
end

-- Hides the HUD and Roblox's own buttons, and keeps the player's hands off the game
local function takeOver(): () -> ()
	local hidden = Kit.hideScreens(gui)
	local core = {}
	for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.EmotesMenu } do
		if StarterGui:GetCoreGuiEnabled(kind) then
			table.insert(core, kind)
			StarterGui:SetCoreGuiEnabled(kind, false)
		end
	end
	return function()
		Store.set("Cutscene", false)
		hidden()
		for _, kind in core do
			StarterGui:SetCoreGuiEnabled(kind, true)
		end
	end
end

local function play(isSkipped: () -> boolean)
	local camera = Workspace.CurrentCamera
	local stage = Instance.new("Folder")
	stage.Name = "Intro"
	stage.Parent = Workspace

	local courier = newActor(COURIER, false, stage)
	local raiders = { newActor(RAIDER, true, stage), newActor(RAIDER, true, stage) }
	local route, missed = buildPath(ROUTE), buildPath(MISSED)
	local cornerAt = route.length - (ROUTE[3] - HOUSE).Magnitude - CORNER * 0.4
	local gunman = Gunman.new(stage)
	local fired = 0
	local puffs = { smoke(courier), smoke(raiders[1]), smoke(raiders[2]) }

	local parcel = (ReplicatedStorage.Assets:WaitForChild("Props"):WaitForChild("DeliveryBox") :: Model):Clone()
	for _, item in parcel:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, false, false, false
		end
	end
	parcel.Parent = stage
	local middle, size = parcel:GetBoundingBox()
	local cargo = Parcels.spot(COURIER) * CFrame.new(0, size.Y / 2, 0) * middle:ToObjectSpace(parcel:GetPivot())
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace:WaitForChild("City"), Workspace.Terrain }
	local step = HOUSE + Vector3.new(13, 0, 15)
	local ground = Workspace:Raycast(step + Vector3.new(0, 12, 0), Vector3.new(0, -20, 0), params)
	local doorstep = Vector3.new(step.X, if ground then ground.Position.Y else 0.5, step.Z)

	-- captions and black bars
	local bars = {}
	for _, bottom in { 0, 1 } do
		table.insert(
			bars,
			Kit.new("Frame", {
				Name = "Bar",
				AnchorPoint = Vector2.new(0, bottom),
				Position = UDim2.fromScale(0, bottom),
				Size = UDim2.fromScale(1, 0.11),
				BackgroundColor3 = Color3.new(),
				Parent = gui,
			})
		)
	end
	local title = Kit.label({
		Name = "Title",
		Parent = gui,
		Text = "Deliver or Get Robbed!",
		Outline = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(1100, 90),
		TextSize = 76,
		Font = Kit.Black,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local tagline = Kit.label({
		Name = "Tagline",
		Parent = gui,
		Text = "Your shift starts now",
		Outline = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.47),
		Size = UDim2.fromOffset(700, 34),
		TextSize = 26,
		TextColor3 = Kit.Color.amber,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local outline = title:FindFirstChild("Outline") :: UIStroke
	local outline2 = tagline:FindFirstChild("Outline") :: UIStroke
	outline.Thickness, outline2.Thickness = 3, 2
	outline.Transparency, outline2.Transparency = 1, 1
	Kit.scale().Parent = title
	Kit.scale().Parent = tagline

	local started = os.clock()
	local cues = { { 0.1, "Notify" }, { TURN, "Late" }, { STOP + 0.9, "Complete" } }
	local shown = false
	while not isSkipped() do
		local t = os.clock() - started
		if t >= LENGTH then
			break
		end
		for i = #cues, 1, -1 do
			if t >= (cues[i][1] :: number) then
				Audio.play(cues[i][2] :: string)
				table.remove(cues, i)
			end
		end

		-- courier: flat out to the corner, then brakes to a halt at the kerb
		local s = if t < TURN
			then START + (cornerAt - START) * t / TURN
			else cornerAt + (route.length - cornerAt) * (1 - (1 - math.min((t - TURN) / (STOP - TURN), 1)) ^ 2.2)
		local drift = math.sin(math.clamp((t - TURN + 0.5) / 1.7, 0, 1) * math.pi) * 0.45
		local car = pose(route, s, 0) * CFrame.Angles(0, -drift, 0)
		place(courier, car, s)
		puffs[1].Enabled = drift > 0.12

		-- raiders: close in, hang back while he shoots, draw level, then miss the turn and spin
		local chaser = car
		for i, raider in raiders do
			-- the first pulls alongside, then drops back and runs wide as the courier turns in
			local gap = if i == 1 then 62 - 32 * ease(t / 4.2) - 15 * ease((t - 7) / 1.4) + 13 * ease((t - 8.7) / 1.4) else 88 - 40 * ease(t / 5.6)
			local side = if i == 1 then 5 * ease((t - 2.4) / 1.6) + 3 * ease((t - 7) / 1.2) - 13 * ease((t - 9) / 1.4) else -3 * ease((t - 3) / 2)
			local late = math.max(0, t - TURN)
			local along = START + (cornerAt - START) * math.min(t, TURN) / TURN - gap + 120 * (1 - (1 - math.min(late / 2.6, 1)) ^ 2)
			local spin = ease((late - 0.25) / 2) * math.pi * (if i == 1 then 2.6 else -1.8)
			local at = pose(missed, along, side + math.sin(t * 3 + i) * 0.8) * CFrame.Angles(0, spin, 0)
			place(raider, at, along)
			if i == 1 then
				chaser = at
				Gunman.place(gunman, at, ease((t - LEAN_OUT) / 0.7) * (1 - ease((t - LEAN_IN) / 0.6)), t)
			end
			puffs[i + 1].Enabled = late > 0.2 and late < 2.4
		end

		-- bullets hit the road round the courier, never the car
		local shot = SHOTS[fired + 1]
		if shot and t >= shot[1] then
			fired += 1
			local aim = car * Vector3.new(shot[2], 0, shot[3])
			Gunman.fire(gunman, Vector3.new(aim.X, 0.1, aim.Z), t)
			Audio.play("Gunshot")
		end

		-- parcel: strapped to the roof, then tossed to the doorstep
		local toss = math.clamp((t - STOP - 0.3) / 0.8, 0, 1)
		local roof = car * cargo
		if toss > 0 then
			local base = parcel:GetPivot()
			local landing = doorstep + Vector3.new(0, size.Y / 2, 0)
			base = CFrame.new(roof.Position:Lerp(landing, toss) + Vector3.new(0, math.sin(toss * math.pi) * 5, 0))
			parcel:PivotTo(base * CFrame.Angles(toss * 2 * math.pi, 0, 0))
		else
			parcel:PivotTo(roof)
		end

		-- shots
		local eye: CFrame
		local fov = 62
		if t < 2.5 then
			local u = ease(t / 2.5)
			eye = CFrame.lookAt((car * CFrame.new(6, 30 - 12 * u, 96 - 26 * u)).Position, (car * CFrame.new(0, 2, 18)).Position)
		elseif t < 3.9 then
			eye = CFrame.lookAt((car * CFrame.new(11, 5, -17)).Position, (car * CFrame.new(3.5, 2, 12)).Position)
			fov = 70
		elseif t < 6 then -- face to face with the man leaning out
			local u = (t - 3.9) / 2.1
			eye = CFrame.lookAt((chaser * CFrame.new(9.5 - u, 6.4, -9.5 + u)).Position, (chaser * CFrame.new(3.6, 4.7, 1)).Position)
			fov = 52
		elseif t < 7.7 then -- over his shoulder, at the car he keeps missing
			eye = CFrame.lookAt((chaser * CFrame.new(8.6, 7.6, 11)).Position, (car * CFrame.new(1, 1.5, 0)).Position)
			fov = 58
		elseif t < 9.5 then
			eye = CFrame.lookAt((car * CFrame.new(17, 6, -17)).Position, (car * CFrame.new(3, 1.5, 7)).Position)
			fov = 66
		elseif t < STOP - 0.6 then
			eye = CFrame.lookAt(
				Vector3.new(219, 6.5, 233),
				car.Position:Lerp(Vector3.new(251, 0, 268), ease((t - TURN - 0.3) / 1.4) * 0.45) + Vector3.new(0, 3, 0)
			)
			fov = 64
		else
			local u = ease((t - STOP + 0.6) / 4.4)
			eye = CFrame.lookAt(Vector3.new(208 + 4 * u, 8 + 3 * u, 237), HOUSE + Vector3.new(0, 4 + 3 * u, 9))
			fov = 60
		end
		local shake = if t < TURN then 0.05 else 0
		camera.CameraType = Enum.CameraType.Scriptable -- every frame: spawning resets it
		camera.CFrame = eye * CFrame.new(math.noise(t * 9, 1) * shake * 4, math.noise(t * 9, 2) * shake * 4, 0)
		camera.FieldOfView = fov

		if t > STOP + 1.1 and not shown then
			shown = true
			for _, text in { title, tagline } do
				Kit.tween(text, 0.6, { TextTransparency = 0 })
			end
			Kit.tween(outline, 0.6, { Transparency = 0 })
			Kit.tween(outline2, 0.6, { Transparency = 0 })
		end
		fade.BackgroundTransparency = if t < 0.6 then t / 0.6 elseif t > LENGTH - 0.5 then (LENGTH - t) / 0.5 else 1
		RunService.PreRender:Wait()
	end

	fade.BackgroundTransparency = 0
	stage:Destroy()
	title:Destroy()
	tagline:Destroy()
	for _, bar in bars do
		bar:Destroy()
	end
	camera.FieldOfView = 70
	camera.CameraType = Enum.CameraType.Custom
end

-- Covers the screen straight away, so the game is not glimpsed before the cutscene
function Intro.prepare()
	gui = Kit.screen("Intro", 100)
	gui.ScreenInsets = Enum.ScreenInsets.None -- the black bars reach past a phone's notch
	fade = Kit.new("Frame", { Name = "Fade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), ZIndex = 5, Parent = gui })
	Store.set("Cutscene", true)
end

-- First visit only, unless GameConfig says otherwise. Someone whose save is slow to load sees it too.
local function wanted(): boolean
	if GameConfig.IntroEveryVisit then
		return true
	end
	local deadline = os.clock() + 8
	while not Store.get("Profile") and os.clock() < deadline do
		task.wait()
	end
	local profile = Store.get("Profile")
	return not (profile and profile.introSeen)
end

-- A new player begins behind the wheel. The screen is still black, so they never see themselves get in.
local function startDriving()
	task.spawn(Net.call, "StartShift")
	local profile = Store.get("Profile")
	local deadline = os.clock() + (if profile and profile.deliveries == 0 then 2.5 else 0)
	while not DriveController.ride and os.clock() < deadline do
		task.wait()
	end
end

-- Roblox may show an advert over the game after it has loaded. The scene waits until the player can see it.
local function watched()
	local til = os.clock() + AD
	while os.clock() < til do
		local ok, covered = pcall(function()
			return (Players.LocalPlayer :: any).Presence == (Enum :: any).PlayerPresence.Loading
		end)
		if not ok or not covered then
			return
		end
		task.wait(0.1)
	end
end

-- Blocks until the cutscene has finished or been skipped
function Intro.run()
	local giveBack = takeOver()
	if not wanted() then
		giveBack()
		startDriving()
		Kit.tween(fade, 0.5, { BackgroundTransparency = 1 })
		task.delay(0.6, gui.Destroy, gui)
		return
	end

	local skipped = false
	local ready = false
	local skip = Kit.button({
		Name = "Skip",
		Parent = gui,
		Text = if Kit.touch then "Skip" else "Skip  ·  any key",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, if Kit.touch then -64 else -20, 0.99, -8),
		Size = UDim2.fromOffset(160, 44),
		BackgroundColor3 = Kit.Color.blue,
		TextSize = 17,
		ZIndex = 6,
		Visible = false,
	}, function()
		skipped = true
	end)
	local pressed = UserInputService.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if ready and (kind == Enum.UserInputType.Keyboard or kind == Enum.UserInputType.Gamepad1) and input.KeyCode ~= Enum.KeyCode.Unknown then
			skipped = true
		end
	end)

	local ok, message = pcall(function()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
		watched()
		pcall(function()
			Players.LocalPlayer:RequestStreamAroundAsync(ROUTE[2], 4)
		end)
		ready = true
		skip.Visible = true
		play(function()
			return skipped
		end)
	end)
	if not ok then
		warn("[Intro] skipped after an error:", message)
		local stage = Workspace:FindFirstChild("Intro")
		if stage then
			stage:Destroy()
		end
		Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	end
	pressed:Disconnect()
	skip.Visible = false
	giveBack()
	startDriving()
	Kit.tween(fade, 0.5, { BackgroundTransparency = 1 })
	task.delay(0.6, gui.Destroy, gui)
	-- the save may still be loading, so keep trying for a little while
	task.spawn(function()
		for _ = 1, 20 do
			if Net.call("Milestone", "Intro") then
				return
			end
			task.wait(1)
		end
	end)
end

return Intro
