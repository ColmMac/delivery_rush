--!strict
-- The client tells us which screens were opened, for analytics and the tutorial. Never used to grant anything of value.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Allowed = require(Shared.AnalyticsConfig).Reports
local MonetizationConfig = require(Shared.MonetizationConfig)
local VehicleConfig = require(Shared.VehicleConfig)

local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)

local Reports = {}
local WINDOW, LIMIT = 5, 25
local recent: { [Player]: { since: number, count: number } } = {}

function Reports.start()
	Network.handle("Report", 0, function(player, what, detail)
		local rule = if type(what) == "string" then Allowed[what] else nil
		if not rule or (detail ~= nil and type(detail) ~= "string") then
			return false
		end
		if type(rule) == "table" then
			if not table.find(rule, detail :: string) then
				return false
			end
		elseif detail and not VehicleConfig.ById[detail] and not MonetizationConfig.ByKey[detail] then
			return false
		end
		local now = os.clock()
		local r = recent[player]
		if not r or now - r.since > WINDOW then
			r = { since = now, count = 0 }
			recent[player] = r
		end
		r.count += 1
		if r.count > LIMIT then
			return false
		end
		Moments.fire("Report", player, { what = what, detail = detail })
		return true
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		recent[player] = nil
	end)
end

return Reports
