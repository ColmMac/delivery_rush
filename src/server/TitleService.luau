--!strict
-- Titles, shown over a player's head for everyone, and the gold name of Courier+ VIPs. All the text is ours or the name
-- Roblox shows anyway, so there is nothing to filter.
local UnlockConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").UnlockConfig)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)

local TitleService = {}

local function mine(player: Player, unlock: UnlockConfig.Unlock): boolean
	local data = DataService.get(player)
	return if unlock.robux then EconomyService.hasPass(player, unlock.robux) else data ~= nil and data.unlocks[unlock.id] == true
end

function TitleService.show(player: Player)
	local data = DataService.get(player)
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not data or not head then
		return
	end
	local old = head:FindFirstChild("Title")
	if old then
		old:Destroy()
	end
	local worn = UnlockConfig.ById[data.title]
	local unlock = if worn and mine(player, worn) then worn else nil
	local vip = EconomyService.hasPass(player, "CourierPlus")
	local humanoid = (player.Character :: Model):FindFirstChildOfClass("Humanoid")
	if humanoid then -- instead of the plain name Roblox draws
		humanoid.DisplayDistanceType = if vip then Enum.HumanoidDisplayDistanceType.None else Enum.HumanoidDisplayDistanceType.Viewer
	end
	if not unlock and not vip then
		return
	end
	local rows = {}
	if vip then
		table.insert(rows, { text = player.DisplayName, top = Color3.fromRGB(255, 240, 170), bottom = Color3.fromRGB(240, 165, 30) })
	end
	if unlock then
		local gold = Color3.fromRGB(255, 196, 38)
		local color = if vip then Color3.new(1, 1, 1) else gold
		table.insert(rows, { text = unlock.name, top = color, bottom = color })
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "Title"
	gui.Size = UDim2.fromScale(7, 0.9 * #rows)
	gui.StudsOffset = Vector3.new(0, 2.45 + 0.45 * #rows, 0)
	gui.MaxDistance = 90
	for i, row in rows do
		local label = Instance.new("TextLabel")
		label.Position = UDim2.fromScale(0, (i - 1) / #rows)
		label.Size = UDim2.fromScale(1, 1 / #rows)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.BuilderSansBold
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Text = row.text
		local shine = Instance.new("UIGradient")
		shine.Rotation = 90
		shine.Color = ColorSequence.new(row.top, row.bottom)
		shine.Parent = label
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Color = Color3.fromRGB(14, 20, 48)
		stroke.Parent = label
		label.Parent = gui
	end
	gui.Parent = head
end

function TitleService.set(player: Player, id: unknown): (boolean, string?)
	local data = DataService.get(player)
	if not data or type(id) ~= "string" then
		return false
	end
	local unlock = UnlockConfig.ById[id]
	if id ~= "" and not (unlock and unlock.kind == "title" and mine(player, unlock)) then
		return false, if unlock and unlock.robux then "That title comes with something in the shop" else "You haven't earned that title yet"
	end
	data.title = id
	TitleService.show(player)
	EconomyService.pushProfile(player)
	return true
end

function TitleService.start()
	Network.handle("SetTitle", 0.5, TitleService.set)
end

return TitleService
