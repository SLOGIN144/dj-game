--!strict
-- Everything that belongs to one plot: the spawn, the owner sign and the tower on the plaza
-- (World/Tower), the elevator doors, and the current floor's room with the bought items, the register
-- and the Move On pad. The room is an interior of its own, far from the plaza (Shared/Util/PlotSpace);
-- the spawn stays on the plaza, facing the tower. Only the server changes these; they replicate to everyone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Art = require(script.Parent.Art)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Blockouts = require(ReplicatedStorage.Shared.Config.Blockouts)
local Bounds = require(ReplicatedStorage.Shared.Util.Bounds)
local Builder = require(script.Parent.Builder)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local PartFactory = require(script.Parent.PartFactory)
local PlotLayout = require(ReplicatedStorage.Shared.Config.PlotLayout)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Seats = require(ReplicatedStorage.Shared.Util.Seats)
local Tower = require(script.Parent.Tower)
local Types = require(ReplicatedStorage.Shared.Types)

local PlotView = {}

local MOVE_ON_COLOUR = Color3.fromRGB(255, 196, 60)
local REGISTER_TEXT = Color3.fromRGB(120, 255, 160)
local REGISTER_FULL = Color3.fromRGB(255, 170, 60)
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

local function billboard(parent: BasePart, size: Vector2, height: number): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(size.X, size.Y) -- scale on a BillboardGui is in studs
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.MaxDistance = 80
	gui.LightInfluence = 0
	gui.Parent = parent
	return gui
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

	local register = Instance.new("Part")
	register.Name = "Register"
	register.Anchored = true
	register.Size = Vector3.new(3, 3, 2)
	register.CFrame = root * CFrame.new(PlotLayout.register + Vector3.new(0, 1.5, 0))
	register.Color = Color3.fromRGB(30, 34, 40)
	register.Parent = plot
	-- Kiosk details (model sheet: plot_register): a glowing screen and a cash drawer.
	local kiosk = register.CFrame
	Builder.part(
		"Screen",
		Vector3.new(2.4, 1.2, 0.3),
		kiosk * CFrame.new(0, 2, -0.6),
		Color3.fromRGB(26, 29, 36),
		register
	)
	Builder.neon(
		"Display",
		Vector3.new(1.8, 0.6, 0.1),
		kiosk * CFrame.new(0, 2, -0.78),
		Color3.fromRGB(120, 255, 160),
		register
	)
	Builder.part(
		"Drawer",
		Vector3.new(2.4, 0.5, 0.2),
		kiosk * CFrame.new(0, -0.2, -1.05),
		Color3.fromRGB(58, 63, 74),
		register
	)
	local registerGui = billboard(register, Vector2.new(6, 2.4), 3.2)
	registerGui.Name = "AmountGui"
	label("Amount", registerGui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.65), REGISTER_TEXT).Text = "$0"
	local hint =
		label("Hint", registerGui, UDim2.fromScale(0, 0.65), UDim2.fromScale(1, 0.35), Color3.new(0.86, 0.86, 0.9))
	hint.Text = "Touch to collect"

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
			PartFactory.ghost(spec, at, folder)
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

-- Puts the register where the layout has it, relative to `at` (the current floor's origin).
local function placeRegister(plot: Model, layout: PlotSpace.Layout, at: CFrame)
	PlotView.register(plot):PivotTo(at * CFrame.new(layout.register + Vector3.new(0, 1.5, 0)))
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
			transparency = if glass then 0.65 else 0.25,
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

-- The door stand where the owner lets queuing guests in (Services/Door): a little podium with a lamp
-- and an owner-only "Let in" prompt.
local function doorStand(plot: Model, layout: PlotSpace.Layout, at: CFrame, folder: Instance)
	local door = layout.door
	if not door then
		return
	end
	local base = at * CFrame.new(door.stand)
	local stand = Builder.part(
		"DoorStand",
		Vector3.new(2.4, 3.4, 1.6),
		base * CFrame.new(0, 1.9, 0),
		Color3.fromRGB(30, 28, 40),
		folder,
		{ collide = true }
	)
	Builder.neon(
		"DoorStandTop",
		Vector3.new(2.6, 0.2, 1.8),
		base * CFrame.new(0, 3.7, 0),
		Color3.fromRGB(255, 196, 60),
		folder
	)
	Builder.neon(
		"Rope",
		Vector3.new(0.2, 0.2, 3.4),
		base * CFrame.new(1.6, 2.4, -2.2),
		Color3.fromRGB(190, 30, 50),
		folder
	)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CheckInPrompt"
	prompt.ActionText = "Let in"
	prompt.ObjectText = "Door"
	prompt.HoldDuration = 0
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = Balance.Door.checkInRange
	prompt.RequiresLineOfSight = false
	-- Attributes before parenting, so the clients' filter sees them at once.
	prompt:SetAttribute("OwnerUserId", plot:GetAttribute("OwnerUserId")) -- only the owner sees it
	prompt:SetAttribute("CheckIn", plotIndex(plot))
	prompt.Parent = stand
end

-- Turns the plaza's elevator door on while the plot has an owner.
local function refreshDoor(plot: Model)
	local prompt = child(plot, "Door"):FindFirstChild("EnterPrompt", true)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = plot:GetAttribute("OwnerUserId") ~= nil and PlotSpace.locationId(plot) ~= nil
	end
end

-- Sets the plot up for a floor: the tower with the new floor on top (World/Tower), the floor's room
-- in the plot's interior, the elevator door inside it and the register. Items and pads start empty; Plots and Shop add the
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
	doorStand(plot, layout, at, shell)
	placeRegister(plot, layout, at)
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

function PlotView.register(plot: Model): BasePart
	return child(plot, "Register") :: BasePart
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
-- free plot's foundation and empties the register.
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
			"Staff",
			"Boost",
			"BoostEndsAt",
			"Set",
			"SetMultiplier",
			"SetCombo",
			"SpeakerBlown",
			"StarDj",
		}
	do
		plot:SetAttribute(attribute, nil)
	end
	placeRegister(plot, PlotSpace.layout(nil), PlotSpace.interiorOrigin(plotIndex(plot)))
	PlotView.setRegister(plot, 0, false)
	Tower.show(plot, 0)
	refreshDoor(plot)
end

-- A glowing pad with a floating label, at a button slot of the plot's location.
local function makePad(plot: Model, name: string, slot: Vector3, colour: Color3, size: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.Size = Vector3.new(size, 0.3, size)
	part.CFrame = PlotSpace.origin(plot) * CFrame.new(slot + Vector3.new(0, 0.15, 0))
	part.Color = colour
	part.Material = Enum.Material.Neon
	part.Transparency = 0.2
	return part
end

-- Takes the item buttons away: only the Move On pad ever stands on the floor now, the rest is bought
-- in the shop.
function PlotView.clearPads(plot: Model)
	child(plot, "Pads"):ClearAllChildren()
end

-- Replaces the button pads with the Move On pad, once the location is finished: stepping on it
-- moves the plot on to `nextName`.
function PlotView.setMoveOn(plot: Model, nextName: string, onTouched: (hit: BasePart) -> ())
	local folder = child(plot, "Pads")
	folder:ClearAllChildren()
	local slots = PlotSpace.layout(PlotSpace.locationId(plot)).buttonSlots
	local slot = slots[PlotLayout.moveOnSlot] or slots[1]
	local part = makePad(plot, "Pad_MoveOn", slot, MOVE_ON_COLOUR, PlotLayout.padSize + 1)
	part:SetAttribute("MoveOn", nextName)
	local gui = billboard(part, Vector2.new(10, 3.6), 3.6)
	gui.Name = "PadGui"
	label("ItemName", gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.5), MOVE_ON_COLOUR).Text = "MOVE ON"
	label("Price", gui, UDim2.fromScale(0, 0.5), UDim2.fromScale(1, 0.5), Color3.new(1, 1, 1)).Text = "to " .. nextName
	part.Touched:Connect(onTouched)
	part.Parent = folder
end

function PlotView.setRegister(plot: Model, amount: number, full: boolean)
	local amountLabel = PlotView.register(plot):FindFirstChild("Amount", true) :: TextLabel
	amountLabel.Text = Format.money(amount)
	amountLabel.TextColor3 = if full then REGISTER_FULL else REGISTER_TEXT
end

return PlotView
