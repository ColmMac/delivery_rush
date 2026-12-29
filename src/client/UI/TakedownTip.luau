--!strict
--[[
	Teaches nitro takedowns once, at the start of a player's very first race: what to hold, a bar that fills while they do,
	and then what to do with it. It lies where the prompts of UI/Coach are otherwise and never takes over the controls.
	Seen, or done, it does not come back ("takedown" in TutorialConfig.Skills).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TakedownConfig = require(Shared.TakedownConfig)

local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Store = require(script.Parent.Parent.Store)
local Takedown = require(script.Parent.Parent.Drive.Takedown)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Plate)
local Prompts = require(script.Parent.Prompts)
local C = Kit.Color

local TakedownTip = {}
local BEFORE, AFTER = 5, 16 -- seconds before and after the green light
local READ = 6 -- seconds of racing with it on the screen that count as having read it
local CHEER = 2.2
local WIDE, TALL = 520, 62 -- between the small map and the nitro

local done = false
local function learned(): boolean
	local p = Store.get("Profile")
	return done or not p or (p.learned or {}).takedown == true
end

local function finish()
	done = true
	task.spawn(function()
		for _ = 1, 5 do
			if Net.call("Milestone", "takedown") then
				return
			end
			task.wait(1)
		end
	end)
end

function TakedownTip.start()
	local gui = Kit.screen("TakedownTip", 15)
	local plate = Kit.block({
		Name = "Tip",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if Kit.touch then -6 else -20),
		Size = UDim2.fromOffset(WIDE, TALL),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = Kit.Glass,
		Visible = false,
	}, { rim = C.amber })
	Kit.scale().Parent = plate
	local content = Kit.new("Frame", { Name = "Content", Parent = plate, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -8), ZIndex = 3 }, {
		Kit.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 12),
		}),
	})
	local picture = Kit.icon(content, "nitro", 0, 0, 38, { LayoutOrder = 1 })
	local function words(name: string, order: number): TextLabel
		return Kit.label({
			Name = name,
			Parent = content,
			LayoutOrder = order,
			Font = Kit.Black,
			Outline = 2,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 30),
			TextSize = 26,
		})
	end
	local first = words("First", 2)
	local cap = Kit.prompt(content, "Shift", 34, { LayoutOrder = 3 })
	local second = words("Second", 4)
	local bar, fill = Kit.bar({ Name = "Charge", Parent = plate, Position = UDim2.new(0, 18, 1, -12), Size = UDim2.new(1, -36, 0, 5), ZIndex = 3 }, C.amber)

	local step, read, cheerTil = "", 0, 0
	local function say(to: string)
		if to == step then
			return
		end
		step = to
		plate.Visible = to ~= ""
		Store.set("TakedownTip", to == "hold")
		if to == "" then
			return
		end
		local hold = to == "hold"
		cap.Visible = hold and Prompts.button("Shift") ~= nil
		if hold then
			first.Text = if Prompts.device() == "Touch" then "HOLD NITRO" else "HOLD"
			second.Text = `FOR {TakedownConfig.Hold} SECONDS`
		else
			first.Text = if to == "hit" then "NOW HIT A CAR!" else "THAT'S A TAKEDOWN!"
			second.Text = ""
		end
		second.Visible, bar.Visible = hold, hold
		Icons.set(picture, if to == "done" then "check" else "nitro")
		Kit.rim(plate, if to == "hit" then C.red elseif hold then C.amber else C.bright)
		if to == "done" then
			Audio.play("StepDone")
		end
		Kit.pop(plate, 0.7, 1, 0.3)
	end
	Prompts.on(function() -- the other button, if they pick up a controller while it is there
		if step == "hold" then
			step = "?"
			say("hold")
		end
	end)
	Store.on("TakedownLanded", function()
		if step ~= "" then
			cheerTil = os.clock() + CHEER
			finish()
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		local me = Store.get("Race")
		if os.clock() < cheerTil and me then
			say("done")
			return
		end
		local at = if me and me.startsAt then Workspace:GetServerTimeNow() - me.startsAt else -math.huge
		local on = not learned() and me ~= nil and (me.stage == "Grid" or me.stage == "Race") and at > -BEFORE and at < AFTER
		if on and at > 0 then
			read += dt
		end
		if not on then
			if read > READ and not done then
				finish()
			end
			say("")
			return
		end
		say(if Takedown.ready then "hit" else "hold")
		fill.Size = UDim2.fromScale(Takedown.charge, 1)
	end)
end

return TakedownTip
