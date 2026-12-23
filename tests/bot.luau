--[[ A simple human-ish driver: follows the GPS line on the left, brakes for corners and stops.
	drive(timeout, untilFn) -> finished, seconds
]]
local process = require("@lune/process")

return function(H)
	local Engine, player = H.Engine, H.player
	local Vehicles, Raids = H.S("VehicleService"), H.S("RaidService")
	local Navigator, RoadNetwork = H.CL("World", "Navigator"), H.shared("RoadNetwork")
	local keys = Engine.keys
	local stats = { maxRoll = 0, off = 0, samples = 0, top = 0 }
	local function drive(timeout, untilFn)
		local start = Engine.now()
		while Engine.now() - start < timeout do
			if untilFn() then
				keys.W, keys.S, keys.A, keys.D = false, false, false, false
				return true, Engine.now() - start
			end
			local v = Vehicles.get(player)
			local target = Navigator.target
			local p, look = v.chassis.Position, v.chassis.CFrame.LookVector
			local speed = v.chassis.AssemblyLinearVelocity:Dot(look)
			if target then
				local route = Navigator.route
				-- lookahead point along the route, offset to the left lane
				local ahead = math.clamp(speed * 0.55, 16, 45)
				local px, pz, dx, dz = target.x, target.z, 0, 0
				local corner = math.huge
				local walked, found = 0, false
				for i = 1, #route - 1 do
					local a, b = route[i], route[i + 1]
					local len = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
					if not found and walked + len >= ahead then
						local t = (ahead - walked) / len
						px, pz = a.x + (b.x - a.x) * t, a.z + (b.z - a.z) * t
						dx, dz = (b.x - a.x) / len, (b.z - a.z) / len
						found = true
					end
					walked += len
					local c = route[i + 2]
					if c and corner == math.huge and math.abs((b.x - a.x) * (c.z - b.z) - (b.z - a.z) * (c.x - b.x)) > 1 then
						corner = walked -- a real turn, not just a junction we drive straight through
					end
				end
				if found then
					px, pz = px + dz * 10, pz - dx * 10
				else
					px, pz = target.x, target.z
				end
				local toX, toZ = px - p.X, pz - p.Z
				local side = toX * -look.Z + toZ * look.X -- right-hand component
				local front = toX * look.X + toZ * look.Z
				local bearing = math.atan2(side, front)
				local steer = bearing + v.chassis.AssemblyAngularVelocity.Y * 0.28 -- anticipate, like a person easing off the key
				keys.D, keys.A = steer > 0.05, steer < -0.05
				local left = math.sqrt((target.x - p.X) ^ 2 + (target.z - p.Z) ^ 2)
				local wanted = 200
				wanted = math.min(wanted, math.sqrt(30 ^ 2 + 2 * 45 * math.max(0, corner - 22)))
				if math.min(left, walked) < 150 then
					wanted = math.min(wanted, math.sqrt(2 * 45 * math.max(0, left - 6)))
				end
				if math.abs(bearing) > 0.7 then
					wanted = math.min(wanted, 16)
				end
				if left < 11 then
					wanted = 0
				end
				keys.W = speed < wanted - 2
				keys.S = speed > wanted + 5 and speed > 1.5
				keys.LeftShift = Raids.isActive(player) and corner > 150
			end
			if process.env.TRACE and stats.samples % 60 == 0 then
				local r = Raids.debug and Raids.debug(player)
				print(string.format("   t%.0f p(%.0f,%.0f) v%.0f head(%.1f,%.1f) tgt(%.0f,%.0f) route%d keys%s%s%s%s %s", Engine.now(), p.X, p.Z, speed, look.X, look.Z, target and target.x or 0, target and target.z or 0, #Navigator.route, keys.W and "W" or "", keys.S and "S" or "", keys.A and "A" or "", keys.D and "D" or "", r or ""))
			end
			stats.top = math.max(stats.top, speed)
			stats.samples += 1
			stats.maxRoll = math.max(stats.maxRoll, 1 - v.chassis.CFrame.UpVector.Y)
			if RoadNetwork.snap(p.X, p.Z).off > 30 then
				stats.off += 1
			end
			Engine.step(1 / 60)
		end
		keys.W, keys.S, keys.A, keys.D = false, false, false, false
		return false, timeout
	end
	return drive, stats
end
