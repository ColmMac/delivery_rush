--!strict
-- What the person at the door thinks of you. Purely for flavour: it never changes the pay.
local Customers = {}

local NAMES = {
	"Mrs Okafor",
	"Mr Lindqvist",
	"Priya",
	"Old Tom",
	"The Baileys",
	"Yuki",
	"Dr Haddad",
	"Marisol",
	"Mr Kowalski",
	"Ngozi",
	"Auntie Bee",
	"Callum",
	"The Ferreiras",
	"Ingrid",
	"Mr Chaudhry",
	"Rosie",
	"Captain Pugh",
	"Leila",
	"The twins",
	"Mr Abara",
}
local LINES = {
	Golden = { "You have no idea what this means to me", "I'll tell everyone about you", "Worth every penny" },
	Fast = { "Already? I only just hung up!", "Were you waiting outside?", "Quickest one yet", "Still warm. Magic" },
	OnTime = { "Right on time, thank you", "Lovely job", "Just when you said", "Pop it there, love. Ta", "Gary says hello. Gary is the cat" },
	Late = { "I'd nearly given up on you", "Traffic, was it?", "Better late than never. Just", "I got hungry and made toast" },
	Damaged = { "It rattles. Should it rattle?", "Was it always in two pieces?", "I'll get the glue" },
}

-- The same address always has the same name
function Customers.name(location: any): string
	if location.kind ~= "House" then
		return location.name
	end
	local hash = 0
	for i = 1, #location.id do
		hash = (hash * 31 + location.id:byte(i)) % 100003
	end
	return NAMES[hash % #NAMES + 1]
end

export type Drop = { onTime: boolean, timeLeft: number, timeLimit: number, integrity: number?, golden: boolean? }

-- Stars out of five, and which set of lines fits
function Customers.mood(drop: Drop): (number, string)
	if drop.integrity and drop.integrity < 0.7 then
		return if drop.onTime then 2 else 1, "Damaged"
	elseif not drop.onTime then
		return 2, "Late"
	elseif drop.golden then
		return 5, "Golden"
	elseif drop.timeLeft / math.max(1, drop.timeLimit) > 0.4 then
		return 5, "Fast"
	end
	return 4, "OnTime"
end

function Customers.line(mood: string, roll: number): string
	local set = LINES[mood]
	return set[math.clamp(math.floor(roll * #set) + 1, 1, #set)]
end

return Customers
