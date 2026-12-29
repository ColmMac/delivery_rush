--!strict
--[[
	What is measured: the steps of every funnel, and the names of the screens a player's own device may report.
	docs/vault/Project/Analytics.md says how to read them.

	Roblox's rules, checked in its own guide on 29 December 2026:
	* 10 funnels at most, onboarding included. All ten are in use, so a new one has to replace another.
	* A step that is skipped over counts as done. So a step that only some players take never goes before one that all of
	  them take: whether they won, lost or gave up is an event instead (Analytics.custom).
	* A funnel can only be split by what is known at its first step.
	* 8,000 different combinations of custom fields: use bands ("3-9"), never exact numbers.
]]
local AnalyticsConfig = {}

-- Once per player, ever. Order matters: saves remember the number reached, so once the game is out only append.
AnalyticsConfig.Onboarding = {
	"Joined",
	"Game loaded",
	"Finished intro",
	"Got in the car",
	"Drove off",
	"Accepted a job",
	"Collected a parcel",
	"First delivery",
	"Accepted a second job",
	"Collected a second parcel", -- the first raiders come now
	"Second delivery",
	"Third delivery",
	"Fifth delivery",
	"Tenth delivery",
}
AnalyticsConfig.ByDeliveries = {
	[1] = "First delivery",
	[2] = "Second delivery",
	[3] = "Third delivery",
	[5] = "Fifth delivery",
	[10] = "Tenth delivery",
} :: { [number]: string }

-- "Starter goals" is the tenth: its steps are the goals themselves (GoalConfig)
AnalyticsConfig.Funnels = {
	Delivery = {
		"Accepted a job",
		"Stopped at the pickup",
		"Collected the parcel",
		"Stopped at the last door",
		"Delivered",
		"Accepted the next job",
	},
	-- From here to Setback, up to "over" the only way to miss a step is to leave the game
	Raid = {
		"Raiders on their way",
		"Chase began",
		"20 seconds in",
		"40 seconds in",
		"Chase over",
		"Still here a minute later",
		"Delivered a parcel",
	},
	Screens = {
		"Opened a screen",
		"10 seconds in",
		"30 seconds in",
		"Closed it",
		"Still here 30 seconds later",
	},
	Setback = {
		"Something went wrong",
		"15 seconds later",
		"1 minute later",
		"3 minutes later",
		"Delivered a parcel",
	},
	Breakdown = {
		"Breakdown on the way",
		"Drove up to it",
		"Began the repair",
		"First job done",
		"All fixed",
		"Delivered a parcel",
	},
	Race = {
		"Invited",
		"Said yes",
		"On the grid",
		"Green light",
		"Lap 1 done",
		"Lap 2 done",
		"Finished",
		"Back in town",
		"Delivered a parcel",
	},
	Garage = {
		"Opened the garage",
		"Opened a section",
		"Tried something",
		"Bought something",
	},
	Shop = {
		"Opened the shop or an offer",
		"Looked for 5 seconds",
		"Tapped a price",
		"Bought it",
	},
} :: { [string]: { string } }

-- Screens by the name the player's device gives them, and what a player looking at one is doing
AnalyticsConfig.Screens = {
	Intro = "Watching the opening scene",
	Garage = "In the garage",
	Shop = "In the shop",
	Season = "Looking at the season pass",
	Gifts = "Sending or opening a gift",
	Personal = "Choosing plates or a horn",
	Jobs = "Looking at the job list",
	Goals = "Looking at the goals",
	Rewards = "Looking at the rewards",
	Depot = "Looking at the depot",
	DailyRewards = "Looking at the daily rewards",
	Results = "Looking at the results",
	Maps = "Looking at the maps",
	Map = "Looking at the road map",
	Settings = "In the settings",
	Repair = "Repairing a breakdown",
} :: { [string]: string }

AnalyticsConfig.GaragePages = {
	Home = "Main page",
	Cars = "Cars",
	Performance = "Performance",
	Looks = "Paint and wraps",
	Body = "Wheels and body",
	Effects = "Effects",
} :: { [string]: string }

return AnalyticsConfig
