--!strict
--[[
	Guard rails along the roads at the edge of each map (server/Fences). They frame the way and stop a car that would
	leave for the empty land beyond. Openings are left on purpose: raiders come in and out through them, and so can anybody
	else. Only a side of a road with nothing further out gets a rail, so nobody is ever kept from an address.
]]
return {
	Beside = 11, -- studs from the edge of the road to the rail: room for a breakdown on the verge
	Section = 24, -- length of a rail
	Run = 8, -- rails in a row, then...
	Gap = 2, -- ...this many left out: 48 studs, four cars wide
	Beyond = 420, -- a road or an address this far out on that side means it is not the edge of the map
	Junction = 34, -- studs kept clear at a junction, from the edge of the road that joins
	Address = 46, -- studs kept clear around a pick-up, a drop-off and where players appear
	Most = 420, -- rails on both maps together
	Barrier = { Height = 7, Thick = 1.4 }, -- the part a car runs into; slippery, so that it slides along rather than stopping
}
