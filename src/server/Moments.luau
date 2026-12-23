--!strict
--[[
	Server-side event bus: "something worth noticing happened to this player".
	Services fire moments where they happen; analytics, tutorial, badges and events listen.
	A handler that errors or yields never affects the code that fired the moment.

	Joined {}                      EnteredCar { id }            Drove { studs, drift }
	Report { what, detail }        Accepted { job }             Collected { job }
	Delivered { job, payout, … }   Cancelled { job }            RaidStarted {} / RaidOver { outcome }
	Cash { amount, balance, kind, sku }   (amount < 0 = spent)  LevelUp { level }
	BoughtCar { id }               BoughtUpgrade { id, part, level }   Painted { id }
	EventBegan { kind }            EventJoined { kind }         EventWon { kind }
	Stat { stat, amount }          Badge { id, tier }           BoughtStyle { id, slot }
	RobuxBought { key }            Claimed { kind }
]]
local Moments = {}

local handlers: { [string]: { (Player, any) -> () } } = {}

function Moments.on(name: string, handler: (Player, any) -> ())
	handlers[name] = handlers[name] or {}
	table.insert(handlers[name], handler)
end

function Moments.fire(name: string, player: Player, info: { [string]: any }?)
	for _, handler in handlers[name] or {} do
		task.spawn(handler, player, info or {})
	end
end

return Moments
