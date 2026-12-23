--!strict
-- The town book: remembers every door a player delivers to, and rewards knowing the town.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BookConfig = require(Shared.BookConfig)
local UnlockConfig = require(Shared.UnlockConfig)

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local DeliveryService = require(script.Parent.DeliveryService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)

local BookService = {}

function BookService.push(player: Player)
	local data = DataService.get(player)
	if data then
		local today = QuestService.today()
		Network.send(
			player,
			"Book",
			{ visits = data.book.visits, paid = data.book.paid, regular = { id = BookConfig.regular(today).id, done = data.book.regular >= today } }
		)
	end
end

local function delivered(player: Player, info: any)
	local data = DataService.get(player)
	if not data then
		return
	end
	local visits = data.book.visits
	for _, id in info.job.dropoffs do
		if BookConfig.IsDoor[id] then
			local before = visits[id] or 0
			visits[id] = math.min(before + 1, 9999)
			local hearts = BookConfig.hearts(visits[id])
			if hearts > BookConfig.hearts(before) and hearts > 1 then
				Network.send(player, "Notice", { icon = "heart", title = `{hearts} hearts!`, body = "This customer knows you now", tone = "good" })
			end
		end
	end
	for _, m in BookConfig.Milestones do
		if not data.book.paid[m.id] and BookConfig.doorsAt(visits, m.heart) >= BookConfig.doorsNeeded(m.doors) then
			data.book.paid[m.id] = true -- before paying, so it can never pay twice
			local title = if m.unlock and EconomyService.unlock(player, m.unlock) then `, title "{UnlockConfig.ById[m.unlock].name}"` else ""
			Network.send(player, "Notice", {
				icon = "book",
				title = `{BookConfig.doorsNeeded(m.doors)} doors at {m.heart} heart{if m.heart > 1 then "s" else ""}!`,
				body = `{m.boost} minutes of 2x cash{title}`,
				tone = "good",
				sound = "Purchase",
			})
			Analytics.custom(player, "BookMilestone", m.heart, `Milestone - {m.id}`)
			QuestService.boost(player, m.boost)
			EconomyService.pushProfile(player)
		end
	end
	if info.job.regularDay then
		Analytics.custom(player, "RegularServed", 1)
	end
	BookService.push(player)
end

function BookService.start()
	DeliveryService.onCompleted(delivered)
end

return BookService
