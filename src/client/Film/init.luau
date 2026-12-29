--!strict
--[[
	Film mode, for the trailer. Studio only: workspace:SetAttribute("Dev", "film"), and "film stop" to end it early.

	Hides everything that is not the game itself, counts down, then plays the song while the car drives itself
	(Autopilot) with two raiders behind it and the camera cuts to the music (Shots). The server puts the car at the start
	and sends the raiders (FilmService). What to film, and when, is in Shared.FilmConfig.

	Every cut is made from the song's own position, so a slow computer drops frames but never drifts off the beat.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local FilmConfig = require(ReplicatedStorage:WaitForChild("Shared").FilmConfig)
local Audio = require(script.Parent.Audio)
local DriveController = require(script.Parent.Drive.DriveController)
local Store = require(script.Parent.Store)
local Raiders = require(script.Parent.World.Raiders)
local Autopilot = require(script.Autopilot)
local Route = require(script.Route)
local Shots = require(script.Shots)

type Take = {
	goesAt: number, -- server time the song starts
	song: Sound,
	pilot: Autopilot.Pilot,
	label: TextLabel,
	drive: () -> any,
	undo: { () -> () },
	playing: boolean,
	clock: number, -- seconds into the film, smoothed for movement
	cut: number, -- which shot is on
	since: number, -- clock at its start
	memory: { [string]: any },
	car: CFrame?,
	travel: CFrame?,
	silent: number,
}

local Film = {}
Film.take = nil :: Take?
Film.cuts = {} :: { { name: string, at: number, wanted: number } } -- when each cut of the last take came, in seconds into the film

local LOAD_TIME = 8 -- seconds the song may take to load

-- Hides everything drawn over the picture, and keeps hiding what the game turns on meanwhile
local function hideScreens(undo: { () -> () }, keep: Instance)
	local shown: { [Instance]: boolean } = {}
	local links: { RBXScriptConnection } = {}
	local over = false
	local function hide(item: Instance)
		if over or item == keep or shown[item] ~= nil or not (item:IsA("ScreenGui") or item:IsA("BillboardGui")) then
			return
		end
		local gui = item :: LayerCollector
		shown[gui] = gui.Enabled
		gui.Enabled = false
		table.insert(
			links,
			gui:GetPropertyChangedSignal("Enabled"):Connect(function()
				if not over and gui.Enabled then
					shown[gui] = true
					gui.Enabled = false
				end
			end)
		)
	end
	for _, place in { Players.LocalPlayer:WaitForChild("PlayerGui"), Workspace } :: { Instance } do
		for _, item in place:GetDescendants() do
			hide(item)
		end
		table.insert(links, place.DescendantAdded:Connect(hide))
	end
	table.insert(undo, function()
		over = true
		for _, link in links do
			link:Disconnect()
		end
		for gui, was in shown do
			(gui :: LayerCollector).Enabled = was
		end
	end)
	for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.EmotesMenu } do
		if StarterGui:GetCoreGuiEnabled(kind) then
			StarterGui:SetCoreGuiEnabled(kind, false)
			table.insert(undo, function()
				StarterGui:SetCoreGuiEnabled(kind, true)
			end)
		end
	end
	pcall(function()
		StarterGui:SetCore("TopbarEnabled", false)
	end)
	table.insert(undo, function()
		pcall(function()
			StarterGui:SetCore("TopbarEnabled", true)
		end)
	end)
end

-- The arrows and the marker of the delivery lie on the road, so hiding the screens does not hide them
local function hideArrows(undo: { () -> () })
	local folder = Workspace:FindFirstChild("Navigation")
	if folder then
		folder.Parent = nil
		table.insert(undo, function()
			folder.Parent = Workspace
		end)
	end
end

local function setVolume(undo: { () -> () }, name: string, share: number)
	local group = Audio.group(name)
	local was = group.Volume
	group.Volume = was * share
	table.insert(undo, function()
		group.Volume = was
	end)
end

-- `told`: the server knows already
function Film.stop(reason: string?, told: boolean?)
	local take = Film.take
	if not take then
		return
	end
	Film.take = nil
	if DriveController.pilot == take.drive then
		DriveController.pilot = nil
	end
	for i = #take.undo, 1, -1 do
		local ok, message = pcall(take.undo[i])
		if not ok then
			warn("[Film] could not put something back:", message)
		end
	end
	Store.set("Filming", false)
	print(`[Film] {reason or "stopped"}`)
	-- the server takes the raiders and the parcel away again
	local remote = ReplicatedStorage:WaitForChild("Remotes"):FindFirstChild("DevCommand") :: RemoteEvent?
	if remote and not told then
		remote:FireServer("film stop")
	end
end

local function begin(goesAt: number)
	Film.stop("starting again", true)
	local camera = Workspace.CurrentCamera
	if not camera or not DriveController.ride then
		warn("[Film] there is no car to film")
		return
	end
	local undo: { () -> () } = {}
	Store.set("Filming", true)

	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn = "Film", true, false
	local label = Instance.new("TextLabel")
	label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	label.Font, label.TextSize = Enum.Font.BuilderSansExtraBold, 160
	label.TextColor3, label.Text = Color3.new(1, 1, 1), ""
	label.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	table.insert(undo, function()
		gui:Destroy()
	end)

	local song = Instance.new("Sound")
	song.Name, song.SoundId, song.Volume = "FilmSong", `rbxassetid://{FilmConfig.Song}`, FilmConfig.SongVolume
	song.Parent = SoundService
	table.insert(undo, function()
		song:Stop()
		song:Destroy()
	end)

	hideScreens(undo, gui)
	hideArrows(undo)
	setVolume(undo, "World", FilmConfig.WorldVolume)
	setVolume(undo, "Interface", 0)
	local kind, fov = camera.CameraType, camera.FieldOfView
	table.insert(undo, function()
		camera.CameraType, camera.FieldOfView = kind, fov
	end)

	local pilot = Autopilot.new(Route.build(FilmConfig.Route))
	local take: Take = {
		goesAt = goesAt,
		song = song,
		pilot = pilot,
		label = label,
		drive = function()
			local now = Film.take
			return Autopilot.read(pilot, if now and now.playing then now.clock else -1)
		end,
		undo = undo,
		playing = false,
		clock = 0,
		cut = 0,
		since = 0,
		memory = {},
		car = nil,
		travel = nil,
		silent = 0,
	}
	Film.cuts = {}
	Film.take = take
	DriveController.pilot = take.drive
end

local function turned(from: CFrame?, at: Vector3, way: Vector3, rate: number, dt: number): CFrame
	local goal = CFrame.lookAt(at, at + way)
	if not from then
		return goal
	end
	return from.Rotation:Lerp(goal.Rotation, 1 - math.exp(-rate * dt)) + at
end

-- The camera, once a frame
local function film(take: Take, dt: number)
	local ride, camera = DriveController.ride, Workspace.CurrentCamera
	if not ride or not camera then
		return
	end
	local chassis = ride.chassis
	local cf = chassis.CFrame
	local ground = Vector3.new(cf.X, if ride.landed then ride.safeY else cf.Y - ride.height, cf.Z)
	-- bumps in the road do not shake the picture
	local last = take.car
	if last then
		ground = Vector3.new(ground.X, last.Y + (ground.Y - last.Y) * (1 - math.exp(-7 * dt)), ground.Z)
	end
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	local v = Vector3.new(chassis.AssemblyLinearVelocity.X, 0, chassis.AssemblyLinearVelocity.Z)
	local car = turned(last, ground, look, 9, dt)
	local travel = turned(take.travel, ground, if v.Magnitude > 12 and v:Dot(look) > 0 then v else look, 6, dt)
	take.car, take.travel = car, travel

	local shots = FilmConfig.Shots
	-- the cut that is due by the middle of this frame, going by the song
	local heard = if take.playing then take.song.TimePosition - FilmConfig.SongStart else 0
	local index = 1
	for i, shot in shots do
		if heard + dt / 2 >= shot.at * FilmConfig.HalfBar then
			index = i
		end
	end
	if index > take.cut then
		take.cut, take.memory = index, {}
		take.since = if take.playing then math.max(take.clock, shots[index].at * FilmConfig.HalfBar) else 0
		if take.playing then
			table.insert(Film.cuts, { name = shots[index].name, at = heard, wanted = shots[index].at * FilmConfig.HalfBar })
		end
	end
	local shot = shots[take.cut]
	local ends = if shots[take.cut + 1] then shots[take.cut + 1].at * FilmConfig.HalfBar else FilmConfig.Length
	local t = math.max(0, take.clock - take.since)
	local raiders = {}
	for id, raider in Raiders.shown() do
		raiders[id] = CFrame.new(0, ground.Y - raider.Y, 0) * raider
	end
	local frame, fov = Shots.frame(shot.name, {
		car = car,
		travel = travel,
		speed = v.Magnitude,
		raiders = raiders,
		path = take.pilot.path,
		s = take.pilot.s,
		u = math.clamp(t / (ends - shot.at * FilmConfig.HalfBar), 0, 1),
		t = t,
		view = shot.view,
		memory = take.memory,
	})
	-- the drop shakes the picture for a moment
	local after = take.clock - FilmConfig.Drop
	local shake = if after >= 0 then 0.016 * math.exp(-after * 3.2) else 0
	local n = take.clock * 15
	frame *= CFrame.Angles(math.noise(n, 0.5) * shake * 2, math.noise(n, 7.5) * shake * 2, math.noise(n, 13.5) * shake)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame, camera.FieldOfView = frame, fov
end

local function update(dt: number)
	local take = Film.take
	if not take then
		return
	end
	local ride = DriveController.ride
	local left = take.goesAt - Workspace:GetServerTimeNow()
	if not take.playing then
		take.label.Text = if left > 0.05 then tostring(math.ceil(left)) else ""
		if left <= 0 then
			if take.song.IsLoaded then
				take.song.TimePosition = FilmConfig.SongStart
				take.song:Play()
				take.song.TimePosition = FilmConfig.SongStart
				take.playing, take.label.Text = true, ""
				take.cut = 0
			elseif left < -LOAD_TIME then
				Film.stop("the song did not load")
				return
			end
		end
	else
		if ride and ride.chassis.Anchored then
			Film.stop("the car was reset")
			return
		end
		local heard = take.song.TimePosition - FilmConfig.SongStart
		take.clock += dt
		local ahead = heard - take.clock
		take.clock += if math.abs(ahead) > 0.12 then ahead else ahead * math.min(1, dt * 6)
		take.silent = if take.song.IsPlaying then 0 else take.silent + dt
		local over = take.clock - FilmConfig.Length
		if over > 0 then
			take.song.Volume = FilmConfig.SongVolume * math.clamp(1 - over / FilmConfig.Hold, 0, 1)
		end
		if over > FilmConfig.Hold then
			Film.stop("finished")
			return
		elseif take.silent > 1 then
			Film.stop("the song stopped")
			return
		end
	end
	film(take, dt)
end

function Film.start()
	if not RunService:IsStudio() then
		return
	end
	Store.on("Film", function(message)
		if message.goesAt then
			begin(message.goesAt)
		else
			Film.stop("stopped", true)
		end
	end)
	Store.on("Raid", function(raid)
		if raid.over == "stolen" then
			Film.stop("the parcel was lost")
		end
	end)
	DriveController.onChanged(function(ride)
		if not ride then
			Film.stop("the car is gone")
		end
	end)
	RunService:BindToRenderStep("DeliveryRushFilm", Enum.RenderPriority.Camera.Value + 4, update)
end

return Film
