--[[
	lune run tools/vault : writes the notes in docs/vault/Reference from the game's own settings, so the tables
	there always match the game. Everything else in the vault is written by hand and is left alone.
]]
local Engine = require("../tests/engine")
local fs = require("@lune/fs")
Engine.loadPlace("build/DeliveryRush.rbxl", false)
local env = Engine.environment({})
local Shared = Engine.service("ReplicatedStorage").Shared
local function R(name)
	return env.require(Shared[name])
end
local Cars, Stats, Style, Jobs, City = R("VehicleConfig"), R("VehicleStats"), R("StyleConfig"), R("DeliveryConfig"), R("CityData")
local Speedway, Rewards, Game = R("SpeedwayConfig"), R("RewardConfig"), R("GameConfig")
local Money = R("MonetizationConfig")
local MPH = Game.SpeedDisplayFactor
local OUT = "docs/vault/Reference"

local function money(n: number): string
	local text = tostring(math.floor(n + 0.5))
	while true do
		local new, count = text:gsub("^(%d+)(%d%d%d)", "%1,%2")
		text = new
		if count == 0 then
			return "£" .. text
		end
	end
end
local function note(path: string, lines: { string })
	fs.writeFile(`{OUT}/{path}.md`, table.concat(lines, "\n") .. "\n")
end
local NOTICE = "> [!info] Made by `lune run tools/vault` from the game's settings. Edits here are overwritten."

for _, dir in { OUT, `{OUT}/Cars` } do
	if not fs.isDir(dir) then
		fs.writeDir(dir)
	end
end

for i, car in Cars.List do
	local full = {}
	for _, part in Stats.UpgradeOrder do
		full[part] = Stats.MaxUpgrade
	end
	local best = Stats.effective(car.id, full)
	local lines = {
		"---",
		"tags: [car]",
		`id: {car.id}`,
		`order: {i}`,
		`price: {car.price}`,
		`tier: {car.tier}`,
		`top_speed_mph: {math.floor(car.topSpeed * MPH + 0.5)}`,
		`tuned_mph: {math.floor(best.topSpeed * MPH + 0.5)}`,
		`launch: {car.accel}`,
		`grip: {car.grip}`,
		`brakes: {car.brake}`,
		`pay_bonus_percent: {math.floor((car.payBonus - 1) * 100 + 0.5)}`,
		`robux_pass: {if car.pass then "true" else "false"}`,
		"---",
		"",
		`*{car.tagline}*`,
		"",
		if car.pass
			then "Comes with an optional game pass; it cannot be bought with cash."
			elseif car.price == 0 then "Every player starts with this car."
			else `Bought in the [[Garage]] for {money(car.price)}.`,
	}
	if car.bonusFor then
		table.insert(lines, `Earns {math.floor(car.bonusAmount * 100 + 0.5)}% more on {Jobs.Types[car.bonusFor].name} jobs.`)
	end
	table.insert(lines, "")
	table.insert(lines, "| Stage | Price for each part |")
	table.insert(lines, "|---|---|")
	for stage = 1, Stats.MaxUpgrade do
		table.insert(lines, `| {stage} | {money(Stats.upgradeCost(car.id, stage))} |`)
	end
	table.insert(lines, "")
	table.insert(lines, "See [[Parts and stages]] and [[Car list]].")
	note(`Cars/{car.name}`, lines)
end

local list = { "---", "tags: [reference]", "---", "", NOTICE, "", "| Car | Price | Top speed | Fully tuned | Pay |", "|---|---|---|---|---|" }
for _, car in Cars.List do
	local full = {}
	for _, part in Stats.UpgradeOrder do
		full[part] = Stats.MaxUpgrade
	end
	table.insert(
		list,
		string.format(
			"| [[%s]] | %s | %d mph | %d mph | +%d%% |",
			car.name,
			if car.pass then "Game pass" elseif car.price == 0 then "Free" else money(car.price),
			car.topSpeed * MPH + 0.5,
			Stats.effective(car.id, full).topSpeed * MPH + 0.5,
			(car.payBonus - 1) * 100 + 0.5
		)
	)
end
note("Car list", list)

local parts = { "---", "tags: [reference]", "---", "", NOTICE, "" }
for _, key in Stats.UpgradeOrder do
	local part = Stats.Upgrades[key]
	table.insert(parts, `## {part.name}\n\n{part.text}.\n\n| Stage | Name | |\n|---|---|---|`)
	for i, stage in part.stages do
		table.insert(parts, `| {if i == 1 then "Stock" else i - 1} | {stage.name} | {stage.text} |`)
	end
	table.insert(parts, "")
end
note("Part list", parts)

local looks = { "---", "tags: [reference]", "---", "", NOTICE, "" }
for _, slot in Style.Slots do
	table.insert(looks, `## {slot.name}\n`)
	if slot.choices then
		table.insert(looks, "| Choice | Price |\n|---|---|")
		for _, choice in slot.choices do
			table.insert(looks, `| {choice.name} | {if choice.pass then `{Money.ByKey[choice.pass].robux} Robux` else money(choice.cost or slot.cost)} |`)
		end
		table.insert(looks, "")
	else
		table.insert(looks, `Any colour, {money(slot.cost)}.\n`)
	end
end
note("Look list", looks)

local jobs = {
	"---",
	"tags: [reference]",
	"---",
	"",
	NOTICE,
	"",
	"| Job | From level | Difficulty | Base pay | Per 100 studs | XP | |",
	"|---|---|---|---|---|---|---|",
}
for _, id in Jobs.Order do
	local job = Jobs.Types[id]
	table.insert(
		jobs,
		`| {job.name} | {job.minLevel} | {job.difficulty} of 5 | {money(job.basePay)} | {money(job.payPerStud * 100)} | {job.xp} | {job.blurb} |`
	)
end
note("Job list", jobs)

local Maps = R("MapConfig")
local places = { "---", "tags: [reference]", "---", "", NOTICE }
for _, map in Maps.List do
	table.insert(places, `\n## {map.name}\n\n| District | x | z |\n|---|---|---|`)
	for _, d in map.districts do
		table.insert(places, `| {d.name} | {d.x} | {d.z} |`)
	end
	local kinds, names = {}, {}
	for _, location in City.Locations do
		if Maps.at(location.x) == map then
			if not kinds[location.kind] then
				table.insert(names, location.kind)
			end
			kinds[location.kind] = (kinds[location.kind] or 0) + 1
		end
	end
	table.sort(names)
	table.insert(places, "\n| Delivery stops | Count |\n|---|---|")
	for _, kind in names do
		table.insert(places, `| {kind} | {kinds[kind]} |`)
	end
end
table.insert(places, string.format("\nOne lap of the [[Speedway]] is %d studs.", Speedway.Length))
note("Place list", places)

local days = { "---", "tags: [reference]", "---", "", NOTICE, "", "| Day | Reward | Cash | Double cash | Big day |", "|---|---|---|---|---|" }
for i, day in Rewards.Daily do
	table.insert(
		days,
		`| {i} | {if day.car then `[[{Cars.ById[day.car].name}]], to keep` else day.name} | {if day.cash then money(day.cash) else ""} | {if day.boost
			then `{day.boost} min`
			else ""} | {if day.big then "Yes" else ""} |`
	)
end
note("Daily reward list", days)
print(`wrote {#Cars.List} cars and 6 lists`)
