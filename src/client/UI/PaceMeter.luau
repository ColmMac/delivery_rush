--!strict
-- The pace meter on the delivery card: where your driving is heading, and what that adds to the pay.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeliveryConfig = require(Shared.DeliveryConfig)
local Format = require(Shared.Format)
local Pace = require(Shared.Pace)
local RoadNetwork = require(Shared.RoadNetwork)
local VehicleConfig = require(Shared.VehicleConfig)

local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Kit = require(script.Parent.Kit)

local PaceMeter = {}
PaceMeter.Height = 38
PaceMeter.share = 0 -- projected share of the clock left on arrival
local LATE = 0.1 -- part of the bar given to running late
local STOP = 3 -- seconds to pull up and unload, for each door

local bar: Frame
local name: TextLabel
local worth: TextLabel
local needle: Frame
local at = 0
local trip = { id = "", length = 0 }

local function place(share: number): number
	return if share < 0 then LATE * math.clamp(1 + share * 4, 0, 1) else LATE + (1 - LATE) * math.min(1, share / Pace.Full)
end

-- Studs still to drive, through every door that is left
local function remaining(d: any): number
	local total = Navigator.distance
	for i = d.stop, #d.job.dropoffs - 1 do
		local a, b = RoadNetwork.LocationById[d.job.dropoffs[i]], RoadNetwork.LocationById[d.job.dropoffs[i + 1]]
		total += RoadNetwork.distance(a.x, a.z, b.x, b.z)
	end
	return total
end

function PaceMeter.build(): Frame
	name = Kit.label({ Position = UDim2.fromOffset(0, 0), Size = UDim2.new(0.6, 0, 0, 18), TextSize = 14 })
	worth = Kit.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.4, 0, 0, 18),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	bar = Kit.new(
		"Frame",
		{ Name = "Pace", BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 66), Size = UDim2.new(1, -28, 0, 34), Visible = false },
		{ name, worth }
	)
	local edges = { { 0, LATE, Pace.Late.color } }
	for i, zone in Pace.Zones do
		local after = Pace.Zones[i + 1]
		table.insert(edges, { place(zone.from), if after then place(after.from) else 1, zone.color })
	end
	for _, edge in edges do
		Kit.new("Frame", {
			Parent = bar,
			Position = UDim2.new(edge[1], 1, 0, 24),
			Size = UDim2.new(edge[2] - edge[1], -2, 0, 7),
			BackgroundColor3 = edge[3],
			BackgroundTransparency = 0.35,
		}, { Kit.corner(3) })
	end
	needle = Kit.new("Frame", {
		Name = "Needle",
		Parent = bar,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0, 27),
		Size = UDim2.fromOffset(6, 17),
		BackgroundColor3 = Kit.Color.text,
		ZIndex = 3,
	}, { Kit.corner(3), Kit.stroke(Kit.Color.bg, 2) })
	return bar
end

-- Call every frame with the active delivery, or nil. Returns whether the meter is showing.
function PaceMeter.update(d: any, dt: number): boolean
	local ride = DriveController.ride
	bar.Visible = d ~= nil and d ~= false and d.deadline ~= nil
	if not bar.Visible then
		trip.id = ""
		return false
	end
	local limit = d.job.timeLimit
	local elapsed = limit - (d.deadline - Workspace:GetServerTimeNow())
	local left = remaining(d)
	local fresh = trip.id ~= d.job.id
	if fresh then
		trip.id, trip.length = d.job.id, d.job.distance
	end
	local typical = VehicleConfig.ById[if ride then ride.id else "Hatchback"].topSpeed * 0.55
	local stops = #d.job.dropoffs - d.stop + 1
	local share = Pace.project(limit, elapsed, trip.length - left, left, typical) - STOP * stops / limit
	PaceMeter.share = if fresh then share else PaceMeter.share + (share - PaceMeter.share) * math.min(1, dt * 3)
	at = if fresh then place(PaceMeter.share) else at + (place(PaceMeter.share) - at) * math.min(1, dt * 6)
	needle.Position = UDim2.new(at, 0, 0, 27)
	local zone = Pace.zone(PaceMeter.share)
	name.Text = `{zone.icon} {zone.name}{if zone == Pace.Late then "" else " pace"}`
	name.TextColor3 = zone.color
	local bonus = d.job.payment * Pace.bonus(PaceMeter.share, DeliveryConfig.Types[d.job.type].tip or DeliveryConfig.PaceBonus)
	worth.Text = if zone == Pace.Late then "Half pay if late" else `+{Format.money(math.floor(bonus / 5) * 5)}`
	return true
end

return PaceMeter
