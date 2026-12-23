--!strict
--[[
	The first five minutes. The server moves a player on when they really do the thing (see TutorialService);
	the client only presents it. Dot, the dispatcher, does the talking. Keep lines short: most players skim.
	`touchSay` replaces `say` on phones and tablets when the controls differ.
]]
export type Step = { id: string, title: string, say: string, touchSay: string? }

local Steps: { Step } = {
	{
		id = "GetIn",
		title = "Hop in",
		say = "Hi, I'm Dot, your dispatcher! That little car is yours. Walk over and press E.",
		touchSay = "Hi, I'm Dot, your dispatcher! That little car is yours. Walk over and tap Drive.",
	},
	{
		id = "Drive",
		title = "Take it for a spin",
		say = "W to go, A and D to steer, S to brake. Give it a try!",
		touchSay = "Hold GAS to go and use the arrows to steer. Give it a try!",
	},
	{
		id = "Phone",
		title = "Find some work",
		say = "Jobs come in on your phone. Press Q to open it.",
		touchSay = "Jobs come in on your phone. Tap it to open.",
	},
	{ id = "Accept", title = "Take the job", say = "An easy one, just for you. Press Accept.", touchSay = "An easy one, just for you. Tap Accept." },
	{ id = "Collect", title = "Pick it up", say = "Follow the blue arrows and stop inside the blue ring. The parcel loads itself." },
	{ id = "Deliver", title = "Beat the clock", say = "Now the green ring! Get there quickly for a bigger tip." },
	{ id = "Upgrade", title = "Spend a little", say = "Lovely driving! Let's make that car faster. Open the Garage, press Tune and buy any upgrade." },
}

return {
	Steps = Steps,
	Done = #Steps + 1,
	DriveStuds = 110,
	FinishCash = 300,
	FinishXP = 80, -- with the first delivery this reaches level 2, which unlocks two new kinds of job
	-- the practice job: close by, with plenty of time
	Job = { pickup = { 150, 480 }, distance = { 380, 700 }, timeFactor = 1.6 },
	-- small extras to try on the way; they tick themselves off
	Extras = {
		Collect = {
			{ id = "Nitro", text = "Hold SHIFT for nitro", touch = "Hold 🔥 for nitro" },
			{ id = "Map", text = "Press M for the map", touch = "Tap the minimap" },
		},
		Deliver = { { id = "Drift", text = "Tap SPACE in a corner to drift", touch = "Hold DRIFT in a corner" } },
	} :: { [string]: { { id: string, text: string, touch: string } } },
}
