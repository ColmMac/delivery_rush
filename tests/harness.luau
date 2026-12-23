-- Boots the built place with one local player and returns handy accessors. Shared by the shorter test files.
local Engine = require("./engine")
local process = require("@lune/process")

return function(options)
	options = options or {}
	local H = { Engine = Engine, passed = 0, failed = 0 }
	function H.check(name, ok, info)
		if ok then
			H.passed += 1
			print("  ok   " .. name)
		else
			H.failed += 1
			print(`  FAIL {name}  {tostring(info or "")}`)
		end
	end
	Engine.loadPlace("build/DeliveryRush.rbxl", options.scenery)
	local service = Engine.service
	H.service = service
	H.Shared = service("ReplicatedStorage").Shared
	-- fill in fake shop and sound ids before anything reads the configs
	local nextId = 100
	for _, name in { "MonetizationConfig", "SoundConfig" } do
		local config = Engine.raw[H.Shared[name]].props
		config.Source = config.Source:gsub("id = 0", function()
			nextId += 1
			return `id = {nextId}`
		end)
	end
	local serverEnv, clientEnv = Engine.environment({}), Engine.environment({})
	H.serverEnv, H.clientEnv = serverEnv, clientEnv
	local Server, Client = service("ServerScriptService").Server, service("StarterPlayer").StarterPlayerScripts.Client
	function H.S(name)
		return serverEnv.require(Server[name])
	end
	function H.CL(...)
		local at = Client
		for _, n in { ... } do
			at = at[n]
		end
		return clientEnv.require(at)
	end
	function H.shared(name)
		return serverEnv.require(H.Shared[name])
	end
	if options.save then
		Engine.stores.DeliveryRush_Player_v1 = { Player_1001 = { data = options.save } }
	end
	Engine.task.spawn(Engine.load(Server, serverEnv))
	local player = Engine.addPlayer("Tester", 1001, true)
	H.player = player
	Engine.fire(service("Players"), "PlayerAdded", player)
	local Points = H.shared("CityData").Points
	Engine.spawnCharacter(player, Points.player.x, Points.player.z)
	Engine.task.spawn(Engine.load(Client, clientEnv))
	Engine.run(2.5)
	H.data = H.S("DataService").get(player)
	H.Store = H.CL("Store")

	function H.remote(name, ...)
		local result
		local args = table.pack(...)
		Engine.task.spawn(function()
			result = table.pack(service("ReplicatedStorage").Remotes[name]:InvokeServer(table.unpack(args, 1, args.n)))
		end)
		for _ = 1, 400 do
			if result then
				break
			end
			Engine.step(1 / 60)
		end
		assert(result, name .. " never answered")
		return table.unpack(result, 1, result.n)
	end
	-- a second person in the server, without a client
	function H.join(name, id)
		local p = Engine.addPlayer(name, id, false)
		Engine.fire(service("Players"), "PlayerAdded", p)
		Engine.spawnCharacter(p, Points.player.x, Points.player.z)
		Engine.run(1)
		return p
	end
	function H.press(code, processed)
		local E = Engine.roblox.Enum
		Engine.fire(service("UserInputService"), "InputBegan", { KeyCode = E.KeyCode[code], UserInputType = E.UserInputType.Keyboard }, processed or false)
		Engine.run(0.3)
	end
	-- put the car somewhere, at rest
	function H.warp(x, z)
		local v = H.S("VehicleService").get(player)
		v.model:PivotTo(Engine.roblox.CFrame.new(x, 0.1, z))
		v.chassis.AssemblyLinearVelocity = Engine.roblox.Vector3.zero
		return v
	end
	-- wait out the fastest plausible trip, then stop at the job's next ring until the stage changes
	function H.nextStop()
		local d = H.Store.get("Delivery")
		local l = H.shared("RoadNetwork").LocationById[d.target]
		Engine.skip(12)
		H.warp(l.x, l.z)
		for _ = 1, 40 do
			Engine.run(0.25)
			local now = H.Store.get("Delivery")
			if not now or now.target ~= d.target then
				return true
			end
		end
		return false
	end
	function H.finish()
		H.check("no script errors", #Engine.errors == 0, Engine.errors[1])
		for _, w in Engine.warnings do
			print("  warn: " .. w:sub(1, 160))
		end
		print(`\n{H.passed} passed, {H.failed} failed`)
		process.exit(if H.failed == 0 then 0 else 1)
	end
	return H
end
