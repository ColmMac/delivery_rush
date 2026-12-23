--!strict
-- Loading screen: covers the first seconds while the town streams in and the save loads.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")

local TIPS = {
	"Stop fully inside the ring to load and unload",
	"Drive faster, earn more: watch the pace meter on the delivery card",
	"Stop in the white middle of the ring for a parking bonus",
	"Press M for the full map",
	"Every on-time delivery builds your streak, up to +30%",
	"Skim past traffic at speed to refill your nitro",
	"Hold the handbrake through a corner to drift and earn nitro",
	"Each car earns extra on one kind of job. Check the showroom",
	"Raiders give up if you keep moving",
	"Golden orders are rare and pay almost three times as much",
	"Upgrades make your current car last longer before the next one",
}
local MIN_SECONDS, MAX_SECONDS = 1.5, 25
local GREEN, INK = Color3.fromRGB(25, 195, 125), Color3.fromRGB(17, 21, 30)

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "Loading"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.ResetOnSpawn = false

local cover = Instance.new("CanvasGroup")
cover.Size = UDim2.fromScale(1, 1)
cover.BackgroundColor3 = INK
cover.BorderSizePixel = 0
cover.Parent = gui

local function label(text: string, y: number, size: number, color: Color3, font: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.new(0.5, 0, 0.5, y)
	l.Size = UDim2.new(0.9, 0, 0, size + 14)
	l.BackgroundTransparency = 1
	l.Text, l.TextSize, l.TextColor3, l.Font = text, size, color, font
	l.TextWrapped = true
	l.Parent = cover
	return l
end
label("DELIVERY RUSH", -46, 46, Color3.new(1, 1, 1), Enum.Font.GothamBlack)
label("Collect. Drive. Get paid.", -4, 18, GREEN, Enum.Font.GothamBold)
local tip = label(TIPS[math.random(#TIPS)], 92, 16, Color3.fromRGB(156, 167, 186), Enum.Font.GothamMedium)

-- a lane with a little van driving along it as things load
local lane = Instance.new("Frame")
lane.AnchorPoint = Vector2.new(0.5, 0.5)
lane.Position = UDim2.new(0.5, 0, 0.5, 48)
lane.Size = UDim2.new(0.5, 0, 0, 6)
lane.BackgroundColor3 = Color3.fromRGB(41, 49, 65)
lane.BorderSizePixel = 0
lane.Parent = cover
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(420, 6)
limit.Parent = lane
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0.04, 1)
fill.BackgroundColor3 = GREEN
fill.BorderSizePixel = 0
fill.Parent = lane
for _, bar in { lane, fill } do
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = bar
end
local van = Instance.new("TextLabel")
van.AnchorPoint = Vector2.new(0.5, 0.5)
van.Position = UDim2.new(1, 0, 0.5, -12)
van.Size = UDim2.fromOffset(34, 34)
van.BackgroundTransparency = 1
van.Text, van.TextSize = "🚚", 26
van.Rotation = 0
van.Parent = fill

gui.Parent = player:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

local started, nextTip = os.clock(), os.clock() + 4
local shown = 0.04
while true do
	local elapsed = os.clock() - started
	local ready = player:GetAttribute("Ready") == true and game:IsLoaded() and ContentProvider.RequestQueueSize < 40
	if (ready and elapsed > MIN_SECONDS) or elapsed > MAX_SECONDS then
		break
	end
	local goal = (if game:IsLoaded() then 0.5 else 0.2) + (if player:GetAttribute("Ready") == true then 0.4 else 0) + math.min(0.08, elapsed / 200)
	shown += (goal - shown) * 0.12
	fill.Size = UDim2.fromScale(shown, 1)
	if os.clock() > nextTip then
		nextTip = os.clock() + 4
		tip.Text = TIPS[math.random(#TIPS)]
	end
	task.wait(0.05)
end
TweenService:Create(fill, TweenInfo.new(0.25), { Size = UDim2.fromScale(1, 1) }):Play()
task.wait(0.25)
TweenService:Create(cover, TweenInfo.new(0.45), { GroupTransparency = 1 }):Play()
task.wait(0.5)
gui:Destroy()
