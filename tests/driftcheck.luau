--[[ lune run tests/driftcheck : prints how each class of car drifts, for tuning by hand ]]
local Engine = require("./engine")
Engine.loadPlace("build/DeliveryRush.rbxl", false)
local env = Engine.environment({})
local Shared = Engine.service("ReplicatedStorage").Shared
local function R(n)
	return env.require(Shared[n])
end
local Stats, Dyn, Geo = R("VehicleStats"), R("VehicleDynamics"), R("VehicleGeometry")
local Vector3, CFrame = Engine.roblox.Vector3, Engine.roblox.CFrame
for _, id in { "Hatchback", "DeliveryVan", "SportsSedan", "Supercar" } do
	for _, mode in { "steer", "handbrake", "tap", "press", "slight", "weave", "slow weave" } do
		local g, stats = Geo[id], Stats.effective(id, {})
		local fps = 60
		local dt = 1 / fps
		local size = Vector3.new(g.width - 0.2, math.min(g.bodyTop, g.clearance + 3) - g.clearance, g.length - 0.4)
		local cy, cz = g.clearance + size.Y / 2, (g.front + g.back) / 2
		local mass = size.X * size.Y * size.Z * 1.6
		local I = Vector3.new(size.Y ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Y ^ 2) * (mass / 12)
		local cf, vel, ang = CFrame.new(0, cy, 0), Vector3.new(0, 0, -math.min(75, stats.topSpeed * 0.75)), Vector3.zero
		local rest, mounts = g.wheel + 0.6, {}
		for _, z in g.axles do
			for _, s in { -1, 1 } do
				table.insert(mounts, Vector3.new(s * g.track / 2, rest - cy, z - cz))
			end
		end
		local state, tele = Dyn.newState(), nil
		local function sim(seconds, input)
			for _ = 1, seconds * fps do
				local contacts = {}
				for i, m in mounts do
					local o = cf * m
					contacts[i] = { distance = math.max(o.Y / cf.UpVector.Y, 0), normal = Vector3.yAxis }
				end
				local f, t
				f, t, tele = Dyn.step(
					stats,
					g.axles[2] - g.axles[1],
					mounts,
					rest,
					{ cframe = cf, velocity = vel, angularVelocity = ang, mass = mass, inertia = I },
					input,
					contacts,
					state,
					dt
				)
				for _ = 1, 4 do
					local h = dt / 4
					vel += (f / mass + Vector3.new(0, -196.2, 0)) * h
					local tl, wl = cf:VectorToObjectSpace(t), cf:VectorToObjectSpace(ang)
					ang = cf:VectorToWorldSpace(wl + Vector3.new(tl.X / I.X, tl.Y / I.Y, tl.Z / I.Z) * h)
					local a = ang.Magnitude * h
					cf = (if a > 1e-9 then CFrame.fromAxisAngle(ang.Unit, a) * cf.Rotation else cf.Rotation) + (cf.Position + vel * h)
				end
			end
		end
		sim(0.3, { throttle = 1, steer = 0, handbrake = false })
		local start, from = vel.Magnitude, cf.Position
		local line, turned = "", 0
		for k = 1, 16 do -- tap: the key is down for 0.1 s, press: 0.2 s. slight: a stick held 60% over
			local steer = if (mode == "tap" and k > 1) or (mode == "press" and k > 2) then 0 elseif mode == "weave"
				then (if (k - 1) // 2 % 2 == 0 then 1 else -1) -- 0.2 s each way
				elseif mode == "slow weave" then (if (k - 1) // 4 % 2 == 0 then 1 else -1) -- 0.4 s each way
				elseif k > 10 then 0
				elseif mode == "slight" then 0.6
				else 1
			local was = math.atan2(vel.X, -vel.Z)
			sim(0.1, { throttle = 1, steer = steer, handbrake = mode == "handbrake" and k <= 4 })
			local d = math.atan2(vel.X, -vel.Z) - was
			turned += (d + math.pi) % (2 * math.pi) - math.pi
			line ..= string.format(" %3.0f/%-3.0f", math.deg(tele.slideAngle), math.deg(turned))
		end
		print(string.format("%-12s %-9s %3.0f>%-3.0f slide/turned every 0.1s:%s", id, mode, start, vel.Magnitude, line))
	end
end
