--!strict
--[[
	A controller has no pointer, so the window on top always has one button chosen: the first that does something. The left
	stick and the D-pad move on from there and A presses it, which Roblox does by itself. B closes the window. Nothing is
	chosen while driving.
]]
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local DailyRewards = require(script.Parent.DailyRewards)
local Gifts = require(script.Parent.Gifts)
local Kit = require(script.Parent.Plate)
local MapScreen = require(script.Parent.MapScreen)
local Maps = require(script.Parent.Maps)
local Personal = require(script.Parent.Personal)
local Phone = require(script.Parent.Phone)
local Results = require(script.Parent.Results)

local Focus = {}

-- The windows looked after here, and what B does in them. The garage, the settings and the repair have their own ways
local CLOSE: { [string]: () -> () } = {
	Phone = Phone.close,
	Results = Results.close,
	DailyRewards = DailyRewards.close,
	Maps = Maps.close,
	Map = MapScreen.close,
	Gifts = Gifts.close,
	Personal = Personal.close,
}
local LAST = { Close = true, PassBack = true } -- can be chosen, but never first

local held: GuiObject? = nil -- what was chosen when last looked, and where that was
local spot = Vector2.zero

local function shown(item: Instance, top: ScreenGui): boolean
	local at: Instance? = item
	while at and at ~= top do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		end
		at = at.Parent
	end
	return at == top
end

-- The first button of a window, or the one closest to `near`
function Focus.pick(top: ScreenGui, near: Vector2?): GuiButton?
	local best, least = nil :: GuiButton?, math.huge
	for _, item in top:GetDescendants() do
		if item:IsA("GuiButton") and item.Selectable and shown(item, top) then
			local at = item.AbsolutePosition
			local rank = if near
				then (at + item.AbsoluteSize / 2 - near).Magnitude
				else (if LAST[item.Name] then 1e10 else 0) + item.SelectionOrder * 1e8 + at.Y * 4096 + at.X
			if rank < least then
				best, least = item, rank
			end
		end
	end
	return best
end

function Focus.step()
	local chosen = GuiService.SelectedObject
	if UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then
		held = nil
		return
	end
	local top = Kit.topPanel()
	if not top then
		if chosen then
			GuiService.SelectedObject = nil
		end
		held = nil
		return
	elseif not CLOSE[top.Name] then
		held = nil
		return
	end
	if not chosen or not shown(chosen, top) then
		-- a page that was drawn again has lost its buttons, so stay where the player was
		local same = held ~= nil and held.Parent == nil
		top.SelectionGroup = true -- the stick stays in the window
		top.SelectionBehaviorUp, top.SelectionBehaviorDown = Enum.SelectionBehavior.Stop, Enum.SelectionBehavior.Stop
		top.SelectionBehaviorLeft, top.SelectionBehaviorRight = Enum.SelectionBehavior.Stop, Enum.SelectionBehavior.Stop
		chosen = Focus.pick(top, if same then spot else nil)
		GuiService.SelectedObject = chosen
	end
	held = chosen
	if chosen then
		spot = chosen.AbsolutePosition + chosen.AbsoluteSize / 2
	end
end

function Focus.start()
	UserInputService.InputBegan:Connect(function(input)
		-- B counts even while a button is chosen. In one place, so that it never closes two windows at once
		local top = if input.KeyCode == Enum.KeyCode.ButtonB then Kit.topPanel() else nil
		local close = top and CLOSE[top.Name]
		if close then
			close()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.1)
			Focus.step()
		end
	end)
end

return Focus
