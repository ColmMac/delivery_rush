--!strict
-- Earned titles, shown over a player's head for everyone. All the text is ours, so there is nothing to filter.
local UnlockConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").UnlockConfig)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)

local TitleService = {}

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
	local unlock = UnlockConfig.ById[data.title]
	if not unlock then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "Title"
	gui.Size = UDim2.fromScale(7, 0.9)
	gui.StudsOffset = Vector3.new(0, 2.9, 0)
	gui.MaxDistance = 90
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 196, 38)
	label.Text = unlock.name
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(14, 20, 48)
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = head
end

function TitleService.set(player: Player, id: unknown): (boolean, string?)
	local data = DataService.get(player)
	if not data or type(id) ~= "string" then
		return false
	end
	local unlock = UnlockConfig.ById[id]
	if id ~= "" and not (unlock and unlock.kind == "title" and data.unlocks[id]) then
		return false, "You haven't earned that title yet"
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
