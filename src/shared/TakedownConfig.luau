--!strict
--[[
	Nitro takedowns: hold the nitro until it is charged, then touch another car and it goes up in a ball of fire. One set
	of rules for every kind of car: raiders, the others in a race (players and ours) and, outside a race, traffic.
	The charge and the hit are worked out on the player's own computer (Drive/Takedown), without cars having to bump; the
	server decides what comes of it (TakedownService).
]]
return {
	Hold = 1.5, -- seconds of nitro in one go until it is charged
	Armed = 1.6, -- seconds it stays charged after the nitro has gone out
	Drop = 1.2, -- seconds in which a charge that was not finished runs out again
	Reach = 2.5, -- studs between two cars that count as a hit
	MinSpeed = 40, -- studs a second; nobody is blown up by a parked car
	Refund = 0.35, -- share of the nitro tank that a takedown gives back

	-- What the server lets through
	Wait = 1.1, -- seconds between two of the same player: less than Hold, so that a bad connection refuses nobody
	Slowest = 20, -- studs a second the car has to be going
	Slack = 60, -- studs the two cars can be apart on the server, which sees both a moment late...
	SlackTime = 0.35, -- ...plus this many seconds of driving

	Raider = { cash = 60, xp = 8 }, -- out of the chase for good. With the last one the chase is over, and won
	Racer = {
		Down = 1.9, -- seconds before one of ours drives on
		Toss = 1.5, -- seconds a player is in the air
		Height = 7, -- studs
		Keep = 0.45, -- share of their speed a player lands with
		Shield = 6, -- seconds afterwards in which nobody can do it to them again
	},
	Traffic = {
		cash = 15,
		xp = 2,
		Pays = 10, -- seconds before the next one is paid for. Blowing them up stays free, but it is not a living
	},
}
