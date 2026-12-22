--!strict
-- Everything that belongs to one plot: the spawn, the owner sign and the tower on the plaza
-- (World/Tower), the elevator doors, and the current floor's room with the bought items, the front desk
-- (World/FrontDesk). The room is an interior of its own, far from the plaza (Shared/Util/PlotSpace);
-- the spawn stays on the plaza, facing the tower. Only the server changes these; they replicate to everyone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Art = require(script.Parent.Art)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Blockouts = require(ReplicatedStorage.Shared.Config.Blockouts)
local Bounds = require(ReplicatedStorage.Shared.Util.Bounds)
local Builder = require(script.Parent.Builder)
local FrontDesk = require(script.Parent.FrontDesk)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local PartFactory = require(script.Parent.PartFactory)
local PlotLayout = require(ReplicatedStorage.Shared.Config.PlotLayout)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Seats = require(ReplicatedStorage.Shared.Util.Seats)
local Tower = require(script.Parent.Tower)
local Types = require(ReplicatedStorage.Shared.Types)

local PlotView = {}

local POP_IN = TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- The plot's own origin on the plaza (the sign, the walkway, the tower).
local function origin(plot: Model): CFrame
	return plot:GetPivot()
end

local function plotIndex(plot: Model): number
	local index = plot:GetAttribute("PlotIndex")
	return if typeof(index) == "number" then index else 1
end

local function child(plot: Model, name: string): Instance
	return plot:FindFirstChild(name) :: Instance
end

local function label(name: string, parent: Instance, position: UDim2, size: UDim2, colour: Color3): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.BackgroundTransparency = 1
	text.Position = position
	text.Size = size
	text.TextColor3 = colour
	text.TextScaled = true
	text.TextStrokeTransparency = 0.4
	text.FontFace = Font.fromEnum(Enum.Font.BuilderSansExtraBold)
	text.Parent = parent
	return text
end

-- Defined below with the other door pieces; the plaza's elevator door is built in setup.
local doorway: (plot: Model, at: CFrame, folder: Instance, action: string, object: string, kind: string) -> ProximityPrompt

function PlotView.setup(plot: Model)
	local root = origin(plot)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 0.4, 6)
	spawn.CFrame = root * CFrame.new(PlotLayout.spawn + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, math.pi, 0)
	spawn.Color = Color3.fromRGB(150, 90, 255)
	spawn.Material = Enum.Material.Neon
	spawn.Transparency = 0.4
	spawn.Parent = plot

	local sign = Instance.new("Part")
	sign.Name = "Sign"
	sign.Anchored = true
	sign.Size = Vector3.new(16, 4, 0.5)
	sign.CFrame = root * CFrame.new(PlotLayout.sign)
	sign.Color = Color3.fromRGB(20, 20, 28)
	sign.Parent = plot
	local signGui = Instance.new("SurfaceGui")
	signGui.Name = "SignGui"
	signGui.Face = Enum.NormalId.Front
	signGui.LightInfluence = 0
	signGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	signGui.PixelsPerStud = 40
	signGui.Parent = sign
	label("Owner", signGui, UDim2.fromScale(0.05, 0.1), UDim2.fromScale(0.9, 0.8), Color3.fromRGB(150, 90, 255))
	for _, x in { -7, 7 } do
		local post = Instance.new("Part")
		post.Name = "SignPost"
		post.Anchored = true
		post.Size = Vector3.new(0.5, PlotLayout.sign.Y - 2, 0.5)
		post.CFrame = root * CFrame.new(PlotLayout.sign.X + x, (PlotLayout.sign.Y - 2) / 2, PlotLayout.sign.Z)
		post.Color = Color3.fromRGB(40, 40, 48)
		post.Parent = plot
	end

	-- A path from the plaza to the tower, under the spawn.
	local towerFront = PlotLayout.tower.centreZ - PlotLayout.tower.depth / 2
	local walkLength = towerFront - 0.5 + PlotLayout.size.Z / 2
	Builder.part(
		"Walkway",
		Vector3.new(12, 0.06, walkLength),
		root * CFrame.new(0, 0.03, -PlotLayout.size.Z / 2 + walkLength / 2),
		Color3.fromRGB(86, 86, 100),
		plot,
		{ material = Enum.Material.Concrete }
	)

	for _, name in { "Shell", "Items", "Pads", "Door" } do
		local folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = plot
	end
	-- The elevator's door on the plaza: anyone may ride up once the plot has an owner.
	local elevator = PlotLayout.elevator
	local doorAt = origin(plot) * CFrame.new(elevator.centre.X, 0, elevator.centre.Z - elevator.size.Z / 2 - 0.3)
	doorway(plot, doorAt, child(plot, "Door"), "Ride up", "Free plot", "Enter")
	PlotView.setOwner(plot, nil)
	Tower.show(plot, 0)
end

-- A location's room into `folder` at `at`: its imported shell model, or its blockout.
local function buildRoom(folder: Instance, locationId: string, at: CFrame)
	PartFactory.clearTerrain(folder)
	folder:ClearAllChildren()
	local art = Art.find(locationId, "Shell")
	if art then
		Art.place(art, at, folder)
		for _, spec in Blockouts[locationId].shell do
			local ghost = PartFactory.ghost(spec, at, folder)
			if ghost and ghost.CanCollide then
				PartFactory.cameraStop(ghost, folder)
			end
		end
		return
	end
	for _, spec in Blockouts[locationId].shell do
		PartFactory.build(spec, at, folder)
	end
end

-- One item into `folder` at `at`: its imported model, or its blockout parts (rising into place
-- with `animate`). An item that replaces an earlier one takes its place in the folder.
-- Marks where guests sit on a lounge: an invisible part at the floor's origin holding one "GuestSeat" attachment
-- per seat (in floor space, looking the way the sitter faces, numbered by "Index"), which every client's guests
-- read (Controllers/Guests). `seats` come from the model that's really there (Util/Seats).
local function markSeats(model: Instance, at: CFrame, seats: { CFrame })
	if #seats == 0 then
		return
	end
	local holder = Instance.new("Part")
	holder.Name = "GuestSeats"
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CFrame = at
	for index, seat in seats do
		local attachment = Instance.new("Attachment")
		attachment.Name = "GuestSeat"
		attachment.CFrame = seat
		attachment:SetAttribute("Index", index)
		attachment.Parent = holder
	end
	holder.Parent = model
end

local function buildItem(folder: Instance, locationId: string, item: Types.Item, at: CFrame, animate: boolean)
	if item.replaces then
		local replaced = folder:FindFirstChild(item.replaces)
		if replaced then
			replaced:Destroy()
		end
	end
	local specs: { Types.PartSpec } = Blockouts[locationId].items[item.id] or {}
	local art = Art.find(locationId, item.id)
	if art then
		local placed = Art.place(art, at * CFrame.new(Bounds.anchor(specs)), folder)
		placed.Name = item.id
		if item.slot == "lounge" then
			-- The imported cushions, read before the blockout's invisible collision copies join them.
			local parts: { Seats.Part } = {}
			for _, part in placed:GetDescendants() do
				if part:IsA("BasePart") then
					table.insert(parts, { name = part.Name, cframe = at:ToObjectSpace(part.CFrame), size = part.Size })
				end
			end
			markSeats(placed, at, Seats.fromParts(parts, Balance.Guests.seatWidth))
		end
		for _, spec in specs do
			PartFactory.ghost(spec, at, placed)
		end
		return
	end
	local model = Instance.new("Model")
	model.Name = item.id
	model.Parent = folder
	if item.slot == "lounge" then
		markSeats(model, at, Seats.fromSpecs(specs, Balance.Guests.seatWidth))
	end
	for _, spec in specs do
		local part = PartFactory.build(spec, at, model)
		if animate then
			local target = part.CFrame
			local transparency = part.Transparency
			part.CFrame = target * CFrame.new(0, -1, 0)
			part.Transparency = 1
			TweenService:Create(part, POP_IN, { CFrame = target, Transparency = transparency }):Play()
		end
	end
end

local DOOR_COLOUR = Color3.fromRGB(150, 90, 255)
local GLASS_DOOR = Color3.fromRGB(170, 200, 235)

-- A door with a prompt: a dark frame, a glowing panel and a light, standing at `at` (bottom centre,
-- facing along -Z). The prompt's attribute `kind` holds the plot's index.
function doorway(
	plot: Model,
	at: CFrame,
	folder: Instance,
	action: string,
	object: string,
	kind: string
): ProximityPrompt
	-- On the plaza the door is glass, so the cabin waiting inside the glass shaft shows through it
	-- (concept 07-elevator-closeup); inside a room it's the glowing panel.
	local glass = kind == "Enter"
	Builder.part(
		"DoorFrame",
		Vector3.new(7, 9, 0.6),
		at * CFrame.new(0, 4.5, 0.2),
		Color3.fromRGB(34, 30, 44),
		folder,
		-- Solid, so the camera never slips out through a doorway; unseen behind the plaza's glass door.
		{ collide = true, transparency = if glass then 1 else 0 }
	)
	local panel = Builder.part(
		"DoorPanel",
		Vector3.new(5, 8, 0.4),
		at * CFrame.new(0, 4.2, -0.2),
		if glass then GLASS_DOOR else DOOR_COLOUR,
		folder,
		{
			material = if glass then Enum.Material.Glass else Enum.Material.Neon,
			transparency = if glass then 0.65 else 0.24, -- under 0.25 the camera stops in front of it
			collide = true,
		}
	)
	local lamp = Builder.neon(
		"DoorLamp",
		Vector3.new(5, 0.4, 0.4),
		at * CFrame.new(0, 8.7, -0.5),
		Color3.fromRGB(255, 214, 160),
		folder
	)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 200, 150)
	light.Brightness = 1.2
	light.Range = 16
	light.Shadows = false
	light.Parent = lamp
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = kind .. "Prompt"
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = 0
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute(kind, plotIndex(plot)) -- anyone may use it; Services/Travel checks the plot
	prompt.Parent = panel
	return prompt
end

-- The elevator door in the current floor's room, which takes anyone back down to the plaza.
local function exitDoor(plot: Model, layout: PlotSpace.Layout, at: CFrame, folder: Instance)
	local exitAt = layout.exit
	if not exitAt then
		return
	end
	doorway(plot, at * exitAt, folder, "Ride down", "Elevator", "Exit")
end

-- Turns the plaza's elevator door on while the plot has an owner.
local function refreshDoor(plot: Model)
	local prompt = child(plot, "Door"):FindFirstChild("EnterPrompt", true)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = plot:GetAttribute("OwnerUserId") ~= nil and PlotSpace.locationId(plot) ~= nil
	end
end

-- Sets the plot up for a floor: the tower with the new floor on top (World/Tower), the floor's room
-- in the plot's interior, the elevator door inside it and the front desk. Items and pads start empty; Plots and Shop add the
-- bought items and the Move On pad.
function PlotView.setLocation(plot: Model, locationId: string)
	local number = PlotSpace.floorNumber(locationId) or 1
	-- The origin first: clients read it when LocationId changes.
	plot:SetAttribute("SpaceOrigin", PlotSpace.interiorOrigin(plotIndex(plot)))
	plot:SetAttribute("LocationId", locationId)
	plot:SetAttribute("Floor", number)
	Tower.show(plot, number)
	child(plot, "Items"):ClearAllChildren()
	child(plot, "Pads"):ClearAllChildren()

	local at = PlotSpace.origin(plot)
	local layout = PlotSpace.layout(locationId)
	local shell = child(plot, "Shell")
	buildRoom(shell, locationId, at)
	exitDoor(plot, layout, at, shell)
	local owner = plot:GetAttribute("OwnerUserId")
	FrontDesk.build(locationId, layout, at, shell, if typeof(owner) == "number" then owner else nil, plotIndex(plot))
	refreshDoor(plot)
end

function PlotView.setOwner(plot: Model, player: Player?)
	plot:SetAttribute("OwnerUserId", if player then player.UserId else nil)
	local owner = child(plot, "Sign"):FindFirstChild("Owner", true) :: TextLabel
	owner.Text = if player then player.DisplayName .. "'s Club" else "Free plot"
	local prompt = child(plot, "Door"):FindFirstChild("EnterPrompt", true)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.ObjectText = if player then player.DisplayName .. "'s tower" else "Free plot"
	end
	refreshDoor(plot)
end

function PlotView.spawn(plot: Model): SpawnLocation
	return child(plot, "Spawn") :: SpawnLocation
end

-- Builds a bought item at the plot's location. With `animate`, blockout parts rise into place
-- and fade in.
function PlotView.showItem(plot: Model, locationId: string, itemId: string, animate: boolean)
	local items: { Types.Item } = Items[locationId] or {}
	for _, item in items do
		if item.id == itemId then
			buildItem(child(plot, "Items"), locationId, item, PlotSpace.origin(plot), animate)
			return
		end
	end
end

-- Removes the room, the items, the pads and the plot's state attributes, takes the tower down to a
-- free plot's foundation (the front desk goes with the room).
function PlotView.clear(plot: Model)
	for _, name in { "Shell", "Items", "Pads" } do
		PartFactory.clearTerrain(child(plot, name))
		child(plot, name):ClearAllChildren()
	end
	for _, attribute in
		{
			"LocationId",
			"SpaceOrigin",
			"Floor",
			"Guests",
			"Queue",
			"Register",
			"Staff",
			"Boost",
			"BoostEndsAt",
			"BoostLuck",
			"Set",
			"SetMultiplier",
			"SetCombo",
			"SpeakerBlown",
			"StarDj",
		}
	do
		plot:SetAttribute(attribute, nil)
	end
	Tower.show(plot, 0)
	refreshDoor(plot)
end

-- The floor has no pads any more: items are bought in the shop and Move On is a screen button (UI/MoveOn).
-- This only empties the "Pads" folder.
function PlotView.clearPads(plot: Model)
	child(plot, "Pads"):ClearAllChildren()
end

-- Shows the register's amount in the front desk's tip jar (a fill level against `cap`, the amount on its sign,
-- orange when `full`) and mirrors it, in whole dollars, as the plot's "Register" attribute (and `full` as
-- "RegisterFull") for the owner's panel (UI/FrontDeskHud).
function PlotView.setRegister(plot: Model, amount: number, cap: number, full: boolean)
	plot:SetAttribute("Register", math.floor(amount))
	plot:SetAttribute("RegisterFull", full)
	local desk = FrontDesk.find(plot)
	if desk then
		FrontDesk.show(desk, amount, cap, full)
	end
end

-- Bills fly out of the plot's tip jar (a collect).
function PlotView.collectBurst(plot: Model)
	local desk = FrontDesk.find(plot)
	if desk then
		FrontDesk.burst(desk)
	end
end

return PlotView
