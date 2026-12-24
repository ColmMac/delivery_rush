--!strict
-- A player's own number plates, white in front and yellow behind, over the ones a car comes with. The words must have been
-- through Roblox's text filter before they get here (Personal.luau).
local PlateFits = require(script.Parent.PlateFits)

local NumberPlates = {}
NumberPlates.Longest = 8

local SIZE = Vector3.new(1.78, 0.54, 0.05)
local WHITE, YELLOW, INK = Color3.fromRGB(244, 244, 239), Color3.fromRGB(250, 204, 52), Color3.fromRGB(22, 24, 29)

-- Capitals, digits and single spaces, as on a real plate; nil if nothing usable is left or it is too long
function NumberPlates.clean(words: string): string?
	local tidy = words:upper():gsub("[^A-Z0-9 ]", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	return if #tidy >= 1 and #tidy <= NumberPlates.Longest then tidy else nil
end

local function make(model: Model, id: string, side: string, words: string)
	local front = side == "front"
	local part = Instance.new("Part")
	part.Name = "OwnPlate"
	part.Size = SIZE
	part.Color = if front then WHITE else YELLOW
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow, part.Massless = false, false, false, false, true
	local at = (PlateFits :: any)[id][side] :: Vector3
	part.CFrame = model:GetPivot() * CFrame.new(at) * CFrame.Angles(0, if front then 0 else math.pi, 0)

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 100
	gui.LightInfluence = 1
	gui.MaxDistance = 140
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.92, 0.86)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansExtraBold
	label.TextScaled = true
	label.TextColor3 = INK
	label.Text = words
	label.Parent = gui
	gui.Parent = part

	local chassis = model:FindFirstChild("Chassis")
	part.Anchored = not chassis or (chassis :: BasePart).Anchored
	if chassis then
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = chassis :: BasePart, part
		weld.Parent = part
		part.Anchored = false
	end
	part.Parent = model
end

-- "" takes them off again
function NumberPlates.fit(model: Model, id: string, words: string)
	for _, child in model:GetChildren() do
		if child.Name == "OwnPlate" then
			child:Destroy()
		end
	end
	if words ~= "" then
		make(model, id, "front", words)
		make(model, id, "back", words)
	end
end

return NumberPlates
