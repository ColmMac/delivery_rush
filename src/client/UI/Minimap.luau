--!strict
-- North-up map in the corner of the screen. Press it, or M, for the full map.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local FullMap = require(script.Parent.FullMap)
local Kit = require(script.Parent.Kit)
local MapView = require(script.Parent.MapView)
local C = Kit.Color

local Minimap = {}
local SIZE, SCALE = 200, 0.3 -- pixels, pixels per stud

function Minimap.start()
	local gui = Kit.screen("Minimap", 9)
	local window = Kit.new("Frame", {
		Name = "Map", Size = UDim2.fromOffset(SIZE, SIZE), BackgroundTransparency = 1, Parent = gui,
		AnchorPoint = if Kit.touch then Vector2.zero else Vector2.new(0, 1),
		Position = if Kit.touch then UDim2.fromOffset(17, 66 + Kit.topInset()) else UDim2.new(0, 17, 1, -17),
	}, { Kit.scale() })
	local clip = Kit.new("Frame", { Name = "Clip", Size = UDim2.fromScale(1, 1), BackgroundColor3 = MapView.Sea, ClipsDescendants = true, Parent = window })
	local view = MapView.create(clip, false)
	local side = 2 * MapView.Extent * SCALE
	view.canvas.Size = UDim2.fromOffset(side, side)

	-- clipping ignores rounded corners, so this rim sits on top and is just thick enough to cover them
	Kit.new("Frame", { Name = "Rim", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = window }, { Kit.corner(12), Kit.stroke(C.bg, 5) })
	Kit.new("TextLabel", {
		Name = "Hint", BackgroundTransparency = 0.1, BackgroundColor3 = C.bg, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -4), Size = UDim2.fromOffset(24, 24), ZIndex = 21,
		Text = if Kit.touch then "+" else "M", TextSize = if Kit.touch then 18 else 13, Parent = window,
	}, { Kit.corner(7) })
	local button = Kit.new("TextButton", { Name = "Open", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 22, Parent = window })
	button.Activated:Connect(FullMap.toggle)

	RunService.RenderStepped:Connect(function()
		local character = Players.LocalPlayer.Character
		local root = character and character.PrimaryPart
		if root then
			local p = root.Position
			view.canvas.Position = UDim2.fromOffset(SIZE / 2 - (p.X + MapView.Extent) * SCALE, SIZE / 2 - (p.Z + MapView.Extent) * SCALE)
			view.update(p, root.CFrame.LookVector, (SIZE / 2 - 15) / SCALE)
		end
	end)
end

return Minimap
