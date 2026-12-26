--!strict
--[[
	Learning by playing. There are no lesson screens: at any moment `pick` looks at what the player is doing and
	returns at most one short prompt, and a skill is ticked off the first time they do it.

	Written for young children, so keep every `text` to a handful of short words. The buttons to press are shown
	as pictures of keys (or by pointing at the button on a touch screen), never described in the text.
]]
export type Step = {
	id: string,
	text: string,
	icon: string,
	action: string?, -- key into Keys: which button does it
	point: { string }?, -- things on the screen to point at, see UI/Coach
}
export type State = {
	driving: boolean,
	thrownOut: boolean, -- not in the car for a few seconds, which should never happen
	deliveries: number,
	stage: string?, -- "ToPickup" | "ToDropoff" while on a delivery
	loading: boolean,
	distance: number, -- to the ring
	speed: number,
	straight: number, -- studs of road ahead before the next turn
	stuck: boolean,
	chased: boolean, -- by raiders, and never escaped any before
	page: string?, -- open menu page such as "Jobs"; the garage is "Garage", then "Showroom" (cars), "Parts" or "Style"
	hasOffer: boolean,
	canUpgrade: boolean, -- has never upgraded, and can pay for one
	upgraded: boolean, -- has fitted a part before
	canClaim: boolean, -- the daily gift is waiting and has never been claimed
	goalDone: boolean, -- a daily goal is finished, its prize is waiting and none was ever collected
	canBuyCar: boolean, -- still on the starter car, and can pay for the next one
	learned: { [string]: boolean },
}

local TutorialConfig = {}

-- Things only the player's own device can see them do. Everything else is worked out from their save.
-- "takedown" is taught in the first race, by UI/TakedownTip.
TutorialConfig.Skills = { "drive", "steer", "nitro", "drift", "goals", "prize", "takedown" }
TutorialConfig.IsSkill = {} :: { [string]: boolean }
for _, skill in TutorialConfig.Skills do
	TutorialConfig.IsSkill[skill] = true
end

-- How many deliveries before each menu button appears, so a new player only sees what they can use
TutorialConfig.MenuAfter = { Jobs = 1, Garage = 1, Map = 1, Rewards = 2, Goals = 3, Depot = 3, Shop = 3 } :: { [string]: number }
TutorialConfig.HelpUntil = 5 -- deliveries; from then on only things never done before are prompted
TutorialConfig.FirstJobTime = 2 -- the first delivery gets this many times the usual limit, so nobody starts by being late
TutorialConfig.Praise = { "Nice!", "Great!", "Awesome!", "Well done!" }

-- Keys as printed, controller buttons by their Roblox names (UI/Prompts says what is on them), and what to point at on a phone
TutorialConfig.Keys = {
	go = { keys = { "W" }, pad = { "ButtonR2" }, touch = { "gas" } },
	steer = { keys = { "A", "D" }, pad = { "Thumbstick1" }, touch = { "steer" } },
	stop = { keys = { "S" }, pad = { "ButtonL2" }, touch = { "brake" } },
	nitro = { keys = { "SHIFT" }, pad = { "ButtonA" }, touch = { "nitro" } },
	drift = { keys = { "A", "D" }, pad = { "Thumbstick1" }, touch = { "steer" } },
	job = { keys = { "N" }, pad = { "ButtonY" } },
	garage = { keys = { "G" }, pad = { "DPadRight" } },
	reset = { keys = { "R" }, pad = { "DPadDown" } },
} :: { [string]: { keys: { string }, pad: { string }, touch: { string }? } }

-- The one thing worth saying right now, or nil to stay quiet
function TutorialConfig.pick(s: State): Step?
	local new = s.deliveries < TutorialConfig.HelpUntil
	if s.chased then
		return { id = "raid", text = "Bad guys! Drive away!", icon = "raider", action = "nitro" }
	end

	-- with the menu open, only ever point at the button that matters on that page
	if s.page then
		if s.page == "Results" then -- the first part is fitted in the garage
			return if s.canUpgrade then { id = "visit", text = "Go to the garage!", icon = "wrench", action = "garage", point = { "ToGarage" } } else nil
		elseif s.page == "Garage" and s.canUpgrade then
			return { id = "parts", text = "Look at the parts!", icon = "wrench", point = { "Upgrade" } }
		elseif s.page == "Garage" and s.canBuyCar then
			return { id = "pick", text = "Pick a new car!", icon = "car", point = { "Cars" } }
		elseif s.page == "Parts" and s.canUpgrade then
			return { id = "upgrade", text = "Make it faster!", icon = "wrench", point = { "Buy" } }
		elseif (s.page == "Garage" or s.page == "Parts") and s.upgraded and s.deliveries < 2 then
			return { id = "leave", text = "Now try it out!", icon = "car", point = { if s.page == "Garage" then "Drive" else "Leave" } }
		elseif s.page == "Showroom" and s.canBuyCar then
			return { id = "pick", text = "Pick a new car!", icon = "car", point = { "Buy", "NewCar" } }
		elseif s.page == "Jobs" and not s.stage and s.hasOffer and s.deliveries < 3 then
			return { id = "choose", text = "Pick a job you like!", icon = "jobs", point = { "Accept" } }
		elseif s.page == "Rewards" and s.canClaim then
			return { id = "claim", text = "Tap to open!", icon = "gift", point = { "Claim" } }
		elseif s.page == "Goals" and s.goalDone and not s.learned.prize then
			return { id = "prize", text = "Tap to get your prize!", icon = "gift", point = { "ClaimGoal" } }
		elseif s.page == "Goals" and not s.learned.goals then
			return { id = "goals", text = "Finish these for big prizes!", icon = "flag", point = { "DailyGoal" } }
		end
		return nil
	end

	if not s.driving then
		return if s.thrownOut then { id = "back", text = "Get back in your car!", icon = "car", action = "reset", point = { "Reset" } } else nil
	end
	if not s.learned.drive and s.deliveries == 0 then
		return { id = "drive", text = "Drive!", icon = "car", action = "go" }
	elseif s.stuck and new then
		return { id = "stuck", text = "Stuck? Try this!", icon = "refresh", action = "reset", point = { "Reset" } }
	elseif not s.learned.steer and s.deliveries == 0 then
		return { id = "steer", text = "Now turn!", icon = "car", action = "steer" }
	end

	if not s.stage then
		if s.deliveries >= 1 and s.canUpgrade then
			return { id = "garage", text = "Make your car faster!", icon = "wrench", action = "garage", point = { "Garage" } }
		elseif s.deliveries >= TutorialConfig.MenuAfter.Rewards and s.canClaim then
			return { id = "gift", text = "You got a gift!", icon = "gift", point = { "Rewards" } }
		elseif s.deliveries >= TutorialConfig.MenuAfter.Goals and not s.learned.goals then
			return { id = "dailygoals", text = "See your daily goals!", icon = "flag", point = { "Goals" } }
		elseif s.deliveries >= TutorialConfig.MenuAfter.Goals and s.goalDone and not s.learned.prize then
			return { id = "goaldone", text = "You finished a daily goal!", icon = "gift", point = { "Goals" } }
		elseif s.canBuyCar then
			return { id = "newcar", text = "Time for a new car!", icon = "car", point = { "Garage" } }
		elseif s.hasOffer and s.deliveries < 3 then
			return { id = "job", text = if s.deliveries == 0 then "Get a job!" else "Get another job!", icon = "jobs", action = "job", point = { "NextJob" } }
		end
		return nil
	end

	if s.deliveries < 2 then
		if s.loading then
			return { id = "wait", text = "Got it!", icon = "box" }
		elseif s.distance < 80 and s.distance > 24 and s.speed < 12 then
			return { id = "ring", text = "Drive into the ring!", icon = "flag", action = "go" }
		elseif s.distance < 80 then
			return { id = "stop", text = "Slow down in the ring!", icon = "flag", action = "stop" }
		elseif s.deliveries == 0 then
			return if s.stage == "ToPickup"
				then { id = "follow", text = "Follow the arrows!", icon = "flag" }
				else { id = "deliver", text = "Now take it to them!", icon = "box" }
		end
	end
	if s.deliveries >= 1 and s.speed > 20 and s.distance > 130 then
		if not s.learned.nitro and s.straight > 150 then
			return { id = "nitro", text = "Go super fast!", icon = "nitro", action = "nitro" }
		elseif s.learned.nitro and not s.learned.drift and s.deliveries >= 2 and s.straight < 110 then
			return { id = "drift", text = "Slide round the corner!", icon = "tyre", action = "drift" }
		end
	end
	return nil
end

return TutorialConfig
