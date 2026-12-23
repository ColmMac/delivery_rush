--!strict
-- While on foot, a tag floats over your parked car so it is never lost.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Format = require(ReplicatedStorage:WaitForChild("Shared").Format)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Navigator = require(script.Parent.Navigator)

local FACE_RANGE = 130 -- a car further away is not the one that was just parked for you

local CarFinder = {}

-- Turns the camera towards a car that has just been parked nearby, so a new player sees it straight away
local function face(car: Vector3, from: Vector3)
	local camera = Workspace.CurrentCamera
	local offset = Vector3.new(car.X - from.X, 0, car.Z - from.Z)
	if camera and offset.Magnitude > 4 and offset.Magnitude < FACE_RANGE then
		local head = from + Vector3.new(0, 2, 0)
		camera.CFrame = CFrame.lookAt(head - offset.Unit * 12 + Vector3.new(0, 5, 0), head)
	end
end

function CarFinder.start()
	local player = Players.LocalPlayer
	local tag = Instance.new("BillboardGui")
	tag.Name = "CarTag"
	tag.Size = UDim2.fromOffset(130, 40)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	tag.AlwaysOnTop = true
	tag.Enabled = false
	tag.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextSize = 16
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = ""
	label.Parent = tag
	tag.Parent = player:WaitForChild("PlayerGui")

	local faced: Model? = nil -- the character already turned towards the car
	task.spawn(function()
		local folder = Workspace:WaitForChild("Vehicles")
		while true do
			local chassis: BasePart? = nil
			if not DriveController.ride then
				for _, model in folder:GetChildren() do
					if model:GetAttribute("Owner") == player.UserId then
						chassis = model:FindFirstChild("Chassis") :: BasePart?
					end
				end
			end
			local from = Navigator.position()
			tag.Enabled = chassis ~= nil and from ~= nil
			if chassis and from then
				tag.Adornee = chassis
				if faced ~= player.Character then
					faced = player.Character
					face(chassis.Position, from)
				end
				label.Text = `Your car\n{Format.distance((chassis.Position - from).Magnitude)}`
			end
			task.wait(0.25)
		end
	end)
end

return CarFinder
