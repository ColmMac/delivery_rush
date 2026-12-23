--!strict
-- Building blocks shared by the phone's pages.
local Net = require(script.Parent.Parent.Net)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local PageKit = {}
PageKit.WIDTH = 296
local WIDTH = PageKit.WIDTH

-- Re-render on store changes, but only while the page is actually on screen
function PageKit.live(container: Frame, topics: { string }, render: () -> ())
	local dirty = true
	local function update()
		if container.Visible then
			dirty = false
			render()
		else
			dirty = true
		end
	end
	for _, topic in topics do
		Store.on(topic, update)
	end
	container:GetPropertyChangedSignal("Visible"):Connect(function()
		if container.Visible and dirty then
			update()
		end
	end)
end

-- Run a remote and surface its refusal message
function PageKit.act(name: string, ...: any): boolean
	local ok, message = Net.call(name, ...)
	if not ok and message then
		Toasts.notice(tostring(message), nil, "warn")
	end
	return ok
end

function PageKit.text(parent: Instance, content: string, x: number, y: number, w: number, size: number, props: { [string]: any }?): TextLabel
	local p: { [string]: any } = {
		Parent = parent,
		Text = content,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, size + 5),
		TextSize = size,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	for k, v in props or {} do
		p[k] = v
	end
	return Kit.label(p)
end

function PageKit.card(parent: Instance, height: number, order: number): Frame
	return Kit.new("Frame", { Parent = parent, LayoutOrder = order, Size = UDim2.fromOffset(WIDTH, height), BackgroundColor3 = C.card }, { Kit.corner(14) })
end

function PageKit.header(parent: Instance, content: string, order: number)
	Kit.label({ Parent = parent, LayoutOrder = order, Text = content, Size = UDim2.fromOffset(WIDTH, 20), TextSize = 13, TextColor3 = C.muted })
end

return PageKit
