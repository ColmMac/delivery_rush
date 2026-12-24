--!strict
-- Every horn. The first is everybody's; the rest come with a gamepass. `sound` is a name in SoundConfig.
export type Horn = { key: string, name: string, sound: string, pass: string? }

local Horns = {}

Horns.List = {
	{ key = "Classic", name = "Classic", sound = "Horn" },
	{ key = "Truck", name = "Truck", sound = "HornTruck", pass = "HornPack" },
	{ key = "Tune", name = "Tune", sound = "HornTune", pass = "HornPack" },
	{ key = "Duck", name = "Duck", sound = "HornDuck", pass = "HornPack" },
	{ key = "Train", name = "Train", sound = "HornTrain", pass = "HornPack" },
} :: { Horn }
Horns.Every = 0.8 -- seconds between two honks

Horns.ByKey = {} :: { [string]: Horn }
for _, horn in Horns.List do
	Horns.ByKey[horn.key] = horn
end

return Horns
