--!strict
-- The touches that make a car somebody's own: words on the number plates, and the horn.
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local HornConfig = require(Shared.HornConfig)
local NumberPlates = require(Shared.NumberPlates)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)
local VehicleService = require(script.Parent.VehicleService)

local Personal = {}
local PLATE_EVERY = 60 -- seconds between two plates of one player. Roblox asks for this, so that nobody chats with them
local platedAt: { [Player]: number } = {}

-- Everybody can read a plate, so the words must pass for everybody. nil when Roblox could not be asked.
local function allowed(player: Player, words: string): boolean?
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(words, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		return nil
	end
	return result == words
end

function Personal.setPlate(player: Player, raw: unknown): (boolean, string?)
	if type(raw) ~= "string" or #raw > 40 then
		return false
	elseif not EconomyService.hasPass(player, "NumberPlate") then
		return false, "Custom plates are in the shop"
	end
	local words = NumberPlates.clean(raw)
	if raw ~= "" and not words then
		return false, `Use 1 to {NumberPlates.Longest} letters and numbers`
	elseif words then
		local left = PLATE_EVERY - (os.clock() - (platedAt[player] or -PLATE_EVERY))
		if left > 0 then
			return false, `You can change your plates again in {math.ceil(left)} seconds`
		end
		platedAt[player] = os.clock()
		local fine = allowed(player, words)
		if fine == nil then
			return false, "Roblox could not check those words. Try again"
		elseif not fine then
			return false, "Roblox doesn't allow those words"
		end
	end
	local data = DataService.get(player) -- the check took a moment
	if not data then
		return false
	end
	data.shop.plate = words or ""
	VehicleService.dress(player)
	EconomyService.pushProfile(player)
	return true
end

function Personal.setHorn(player: Player, key: unknown): (boolean, string?)
	local data, horn = DataService.get(player), if type(key) == "string" then HornConfig.ByKey[key] else nil
	if not data or not horn then
		return false
	elseif horn.pass and not EconomyService.hasPass(player, horn.pass) then
		return false, "That horn is in the shop"
	end
	data.shop.horn = horn.key
	VehicleService.dress(player)
	EconomyService.pushProfile(player)
	return true
end

-- The driver has already heard it; everybody else does when the car's HornAt changes
function Personal.honk(player: Player): boolean
	local vehicle = VehicleService.get(player)
	if not vehicle or not vehicle.seat.Occupant then
		return false
	end
	vehicle.model:SetAttribute("HornAt", Workspace:GetServerTimeNow())
	return true
end

-- What was fine once may not be any more, so the words of a saved plate are checked again
function Personal.addPlayer(player: Player)
	task.spawn(function()
		local data = DataService.get(player)
		local words = if data then data.shop.plate else ""
		if data and words ~= "" and allowed(player, words) == false and data.shop.plate == words then
			data.shop.plate = ""
			VehicleService.dress(player)
			EconomyService.pushProfile(player)
		end
	end)
end

function Personal.removePlayer(player: Player)
	platedAt[player] = nil
end

function Personal.start()
	Network.handle("SetPlate", 2, Personal.setPlate)
	Network.handle("SetHorn", 0.2, Personal.setHorn)
	Network.handle("Horn", HornConfig.Every * 0.8, Personal.honk)
end

return Personal
