--!strict
-- Short celebratory effects shared by the tutorial, receipts, level-ups and events. Purely decorative.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Kit = require(script.Parent.Kit)
local C = Kit.Color

local Juice = {}
local gui: ScreenGui
local flash: Frame
local COLORS = { C.accent, C.amber, C.blue, C.red, Color3.fromRGB(206, 134, 214), Color3.new(1, 1, 1) }

type Bit = { frame: Frame, x: number, y: number, vx: number, vy: number, spin: number, life: number }
local bits: { Bit } = {}
local spare: { Frame } = {}
local MAX_BITS = 110

local function viewport(): Vector2
	local camera = Workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1280, 720)
end

local function launch(x: number, y: number, vx: number, vy: number, color: Color3)
	if #bits >= MAX_BITS then
		return
	end
	local frame = table.remove(spare) or Kit.new("Frame", { Name = "Bit", AnchorPoint = Vector2.new(0.5, 0.5), Parent = gui }) :: Frame
	local size = math.random(7, 13)
	frame.Size = UDim2.fromOffset(size, math.floor(size * 0.6))
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 0
	frame.Visible = true
	table.insert(bits, { frame = frame, x = x, y = y, vx = vx, vy = vy, spin = math.random(-400, 400), life = 1.5 + math.random() * 0.8 })
end

-- Two cannons from the bottom corners; `power` 1 is a normal celebration
function Juice.confetti(power: number?)
	local v, p = viewport(), power or 1
	for i = 1, math.floor(34 * p) do
		local left = i % 2 == 0
		launch(if left then 0 else v.X, v.Y * 0.8, (if left then 1 else -1) * v.X * (0.15 + math.random() * 0.5), -v.Y * (0.8 + math.random() * 0.7), COLORS[math.random(1, #COLORS)])
	end
end

-- Little burst from one point on screen, in one colour
function Juice.burst(x: number, y: number, color: Color3, count: number?)
	for _ = 1, count or 12 do
		local a, speed = math.random() * math.pi * 2, 120 + math.random() * 260
		launch(x, y, math.cos(a) * speed, math.sin(a) * speed - 160, color)
	end
end

function Juice.flash(color: Color3, strength: number)
	flash.BackgroundColor3 = color
	flash.BackgroundTransparency = 1 - strength
	Kit.tween(flash, 0.45, { BackgroundTransparency = 1 })
end

-- Pops an element up and lets it settle. The element needs a UIScale child named "Pop".
function Juice.pop(object: GuiObject, amount: number?)
	local scale = object:FindFirstChild("Pop") :: UIScale?
	if not scale then
		return
	end
	scale.Scale = 1 + (amount or 0.18)
	Kit.tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- Big centred words that rise and fade: "Perfect stop!", "Level 4!"
function Juice.shout(text: string, color: Color3, size: number?)
	local label = Kit.new("TextLabel", {
		Name = "Shout", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(700, 60), Text = text, TextSize = size or 40, Font = Kit.Black, TextColor3 = color, Parent = gui,
	})
	local stroke = Kit.new("UIStroke", { Color = C.bg, Thickness = 4, Parent = label })
	local scale = Kit.new("UIScale", { Scale = 0.4, Parent = label })
	Kit.tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(0.9, function()
		Kit.tween(label, 0.5, { TextTransparency = 1, Position = UDim2.fromScale(0.5, 0.36) })
		Kit.tween(stroke, 0.5, { Transparency = 1 })
		task.wait(0.5)
		label:Destroy()
	end)
end

function Juice.start()
	gui = Kit.screen("Juice", 40)
	flash = Kit.new("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	RunService.RenderStepped:Connect(function(dt)
		for i = #bits, 1, -1 do
			local b = bits[i]
			b.life -= dt
			if b.life <= 0 then
				b.frame.Visible = false
				table.insert(spare, b.frame)
				table.remove(bits, i)
			else
				b.vy += 900 * dt
				b.vx *= 1 - 0.9 * dt
				b.x += b.vx * dt
				b.y += b.vy * dt
				b.frame.Position = UDim2.fromOffset(b.x, b.y)
				b.frame.Rotation += b.spin * dt
				b.frame.BackgroundTransparency = math.clamp(1 - b.life * 2, 0, 1)
			end
		end
	end)
end

return Juice
