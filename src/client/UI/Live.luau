--!strict
-- Draws a page again when a store topic changes, but only while the page is actually on screen.
local GuiService = game:GetService("GuiService")

local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)

return function(container: Frame, topics: { string }, render: () -> ())
	local dirty = true
	local function update()
		if container.Visible then
			dirty = false
			local selected = GuiService.SelectedObject
			local held = selected ~= nil and selected:IsDescendantOf(container)
			render()
			-- the button a controller was on may be gone: it stays on the page instead of losing its place
			if held and selected and not selected:IsDescendantOf(container) then
				Kit.focus(container, selected.Name)
			end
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
