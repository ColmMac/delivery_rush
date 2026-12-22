--!strict
--[[
	"Courier of the week" board beside the spawn: most delivery money earned this quest week.
	Scores live in a separate ordered store for each week, so old weeks simply stop being read.
	Nothing here affects saves or money, so a failed request only means an older list.
]]
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CityData = require(Shared.CityData)
local Format = require(Shared.Format)
local DataService = require(script.Parent.DataService)

local LeaderboardService = {}
local ROWS, REFRESH = 8, 120
local names: { [number]: string } = {}
local submitted: { [Player]: number } = {}
local rows: { TextLabel } = {}
local stores: { [number]: OrderedDataStore } = {}

local function thisWeek(): number
	return os.time() // 86400 // 7 -- the same week the quests use
end

local function storeFor(week: number): OrderedDataStore?
	if not stores[week] then
		local ok, result = pcall(function()
			return DataStoreService:GetOrderedDataStore(`DeliveryRush_Week_{week}`)
		end)
		if not ok then
			return nil
		end
		stores[week] = result
	end
	return stores[week]
end

-- DeliveryService calls this for every paid delivery
function LeaderboardService.record(player: Player, cash: number)
	local data = DataService.get(player)
	if data then
		local week = thisWeek()
		if data.weekly.week ~= week then
			data.weekly = { week = week, earned = 0 }
		end
		data.weekly.earned += math.max(0, math.floor(cash))
	end
end

function LeaderboardService.submit(player: Player)
	local data = DataService.get(player)
	local week = thisWeek()
	if not DataService.persistent(player) then
		return -- an unsaved session starts from zero and would overwrite the real score
	end
	if not data or data.weekly.week ~= week or data.weekly.earned <= 0 or submitted[player] == data.weekly.earned then
		return
	end
	local board, earned = storeFor(week), data.weekly.earned
	if board then
		local ok = pcall(function()
			board:SetAsync(tostring(player.UserId), earned)
		end)
		if ok and player.Parent then
			submitted[player] = earned
		end
	end
end

local function nameOf(userId: number): string
	if not names[userId] then
		local ok, result = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		if not ok then
			return "Courier"
		end
		names[userId] = result
	end
	return names[userId]
end

function LeaderboardService.refresh(): boolean
	local board = storeFor(thisWeek())
	local ok, entries = false, nil
	if board then
		ok, entries = pcall(function()
			return board:GetSortedAsync(false, ROWS):GetCurrentPage()
		end)
	end
	if not ok or not entries then
		if rows[1] and rows[1].Text == "" then
			rows[1].Text = "Rankings need the published game"
		end
		return false
	end
	for i = 1, ROWS do
		local entry = entries[i]
		rows[i].Text = if entry
			then `{i}.  {nameOf(tonumber(entry.key) or 0)}   {Format.money(entry.value)}`
			elseif i == 1 then "No deliveries yet. Be the first!"
			else ""
	end
	return true
end

function LeaderboardService.removePlayer(player: Player)
	LeaderboardService.submit(player)
	submitted[player] = nil
end

local function build()
	local spawnPoint = CityData.Points.player
	local model = Instance.new("Model")
	model.Name = "Leaderboard"
	local function part(name: string, size: Vector3, offset: Vector3, color: Color3): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color = name, size, color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CFrame = CFrame.new(spawnPoint.x + 17, 0.6, spawnPoint.z + 9) * CFrame.new(offset)
		p.Parent = model
		return p
	end
	local dark = Color3.fromRGB(24, 28, 38)
	part("Post", Vector3.new(0.8, 3, 0.8), Vector3.new(-5, 1.5, 0), dark)
	part("Post", Vector3.new(0.8, 3, 0.8), Vector3.new(5, 1.5, 0), dark)
	local face = part("Board", Vector3.new(13, 8.5, 0.6), Vector3.new(0, 7.2, 0), dark)
	part("Trim", Vector3.new(13.4, 0.5, 0.8), Vector3.new(0, 11.6, 0), Color3.fromRGB(25, 195, 125))
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Rankings"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud, gui.MaxDistance = 40, 120
	local function line(text: string, y: number, size: number, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position, label.Size = UDim2.fromOffset(24, y), UDim2.new(1, -48, 0, size + 6)
		label.Font, label.TextSize, label.TextColor3, label.Text = Enum.Font.GothamBold, size, color, text
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.Parent = gui
		return label
	end
	line("COURIERS OF THE WEEK", 14, 32, Color3.fromRGB(25, 195, 125))
	for i = 1, ROWS do
		rows[i] = line("", 24 + i * 34, 24, if i == 1 then Color3.fromRGB(247, 201, 72) else Color3.fromRGB(240, 242, 246))
	end
	gui.Parent = face
	model.Parent = Workspace
end

function LeaderboardService.start()
	build()
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				LeaderboardService.submit(player)
			end
			LeaderboardService.refresh()
			task.wait(REFRESH)
		end
	end)
end

return LeaderboardService
