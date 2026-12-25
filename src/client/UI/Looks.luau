--!strict
-- Pictures of looks for the shop and the season pass, and the press that tries them on in the garage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StyleConfig = require(ReplicatedStorage:WaitForChild("Shared").StyleConfig)

local Audio = require(script.Parent.Parent.Audio)
local Store = require(script.Parent.Parent.Store)
local Garage = require(script.Parent.Garage)
local Kit = require(script.Parent.Plate)
local Preview = require(script.Parent.Preview)

export type Look = { slot: string, choice: number }

local Looks = {}

-- Kept between redraws, for each page by itself: each is a whole car, drawn several times over
local books: { [string]: { [string]: Frame } } = {}
local pictures: { [string]: Frame } = {} -- of the page being drawn

-- Call before a page is drawn again, and Looks.drop after it
function Looks.keep(page: string)
	pictures = books[page] or {}
	books[page] = pictures
	for _, picture in pictures do
		picture.Parent = nil
	end
end

function Looks.drop() -- the ones the page no longer shows
	for key, picture in pictures do
		if not picture.Parent then
			picture:Destroy()
			pictures[key] = nil
		end
	end
end

-- What these look like: a roof item or an effect by itself, anything else on the player's own car
function Looks.picture(parent: Instance, looks: { any }, x: number, y: number, w: number, h: number)
	local p = Store.get("Profile")
	local wanted: any = {}
	for _, look in looks do
		wanted[look.slot] = look.choice
	end
	local id = Garage.carFor(wanted)
	local style = table.clone(p.styles[id] or {})
	local option = if #looks == 1 then StyleConfig.choice(looks[1].slot, looks[1].choice) else nil
	local model = option and option.model
	local effect = option ~= nil and (looks[1].slot == "smoke" or looks[1].slot == "flame")
	local parts = { `{model or (if effect then option.name else id)} {w}` }
	if not model and not effect then
		for slot, choice in wanted do
			style[slot] = choice
		end
		for _, slot in StyleConfig.Slots do
			table.insert(parts, tostring(style[slot.key]))
		end
	end
	local key = table.concat(parts, "/")
	while pictures[key] and pictures[key].Parent do -- already on the page: the same car shown twice needs two pictures
		key ..= "+"
	end
	local picture = pictures[key]
	if not picture then
		picture = Kit.new("Frame", { Name = "Look", BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = 3 })
		pictures[key] = picture
		picture.Parent = parent
		if effect then
			Preview.effect(picture, looks[1].slot, option)
		elseif model then
			local catalogue = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("Parts")
			Preview.part(catalogue and catalogue:FindFirstChild(model), picture, Vector3.new(-0.7, 0.35, -1))
		else
			Preview.create(picture, id, style, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
		end
	end
	picture.Parent = parent
end

-- Makes something open the garage with these looks on the player's car. Back leads to the page `back` again
function Looks.tryOn(plate: Instance, name: string, looks: { any }, size: UDim2, back: string)
	local button = Kit.new("TextButton", { Name = name, Parent = plate, BackgroundTransparency = 1, Size = size, ZIndex = 9 })
	button.Activated:Connect(function()
		Looks.wear(looks, back)
	end)
end

function Looks.wear(looks: { any }, back: string)
	Audio.play("Click")
	local wanted: any = {}
	for _, look in looks do
		wanted[look.slot] = look.choice
	end
	local Phone = require(script.Parent.Phone) :: any
	Phone.close()
	local function again()
		Phone.open(back)
	end
	if not Garage.tryOn(wanted, looks[1].slot, again) then
		again()
	end
end

return Looks
