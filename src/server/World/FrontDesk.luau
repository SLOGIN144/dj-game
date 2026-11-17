--!strict
-- The front desk on every floor (docs/superpowers/specs/2026-11-16-front-desk-design.md): a folding table by the
-- elevator where the owner lets queuing guests in ("Let in", E) and empties the tip jar ("Collect", F). It replaces
-- the old door stand and register. The imported model `<floor>_front_desk` (ServerStorage › Art › <floor>) replaces
-- the blockout through Art.prop; both use the same part names: Desk, Clipboard, Lamp, RopePost1, RopePost2, Rope,
-- Jar, Fill1..Fill5 and AmountSign, with the pivot at the bottom centre of the table and the front facing the room.
--
-- The prompts are drawn by the owner's client (UI/FrontDeskHud, Style Custom); the server checks every trigger
-- (Services/Door, Services/Economy). The jar's fill and its sign are set here, so visitors see them too.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(script.Parent.Art)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Builder = require(script.Parent.Builder)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Jar = require(ReplicatedStorage.Shared.Economy.Jar)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)

local FrontDesk = {}

local NAME = "FrontDesk"
local TOP = 0.2 -- the floor's surface (Config/Blockouts/FloorKit)

local rgb = Color3.fromRGB
local PLASTIC = rgb(232, 230, 222)
local METAL = rgb(120, 124, 136)
local BOARD = rgb(170, 120, 70)
local ROPE = rgb(190, 30, 50)
local BRASS = rgb(214, 170, 72)
local BILLS = rgb(96, 186, 92)
local GLASS = rgb(200, 230, 245)
local JAR_TRANSPARENCY = 0.7

local JAR_AT = Vector3.new(-1.55, 0, 0.15) -- the jar on the desk's elevator half (its right, seen from the room); as the model
local JAR_SIZE = Vector3.new(1.6, 2.4, 1.6)

-- The blockout, in the desk's own space (`cf`: bottom centre of the table, -Z its front, towards the room; +X its
-- left seen from the room, the end the queue starts at).
local function blockout(model: Model, cf: CFrame, size: Vector3)
	local top = size.Y
	Builder.part(
		"Desk",
		Vector3.new(size.X, 0.3, size.Z),
		cf * CFrame.new(0, top - 0.15, 0),
		PLASTIC,
		model,
		{ collide = true, shadow = true }
	)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			Builder.part(
				"DeskLeg",
				Vector3.new(0.2, top - 0.3, 0.2),
				cf * CFrame.new(x * (size.X / 2 - 0.3), (top - 0.3) / 2, z * (size.Z / 2 - 0.3)),
				METAL,
				model,
				{ collide = true } -- the solid top must stand on solid legs, or MapCheck reads it as floating (docs/traps.md)
			)
		end
	end
	Builder.part("Clipboard", Vector3.new(0.9, 0.08, 1.2), cf * CFrame.new(1.25, top + 0.04, -0.35), BOARD, model)
	Builder.part(
		"ClipboardPaper",
		Vector3.new(0.75, 0.02, 0.95),
		cf * CFrame.new(1.25, top + 0.09, -0.3),
		rgb(250, 250, 245),
		model
	)
	Builder.part(
		"Lamp",
		Vector3.new(0.6, 0.5, 0.6),
		cf * CFrame.new(2.4, top + 1.1, 0.8),
		rgb(255, 214, 160),
		model,
		{ material = Enum.Material.Neon, light = { colour = rgb(255, 200, 150), brightness = 0.8, range = 8 } }
	)
	Builder.part("LampStem", Vector3.new(0.12, 0.9, 0.12), cf * CFrame.new(2.4, top + 0.45, 0.8), METAL, model)
	-- The rope along the queue's room side, from the desk's queue end towards the middle ("line up here").
	for index, x in { 3.75, 5.95 } do
		Builder.part(
			"RopePost" .. index,
			Vector3.new(0.35, 2.6, 0.35),
			cf * CFrame.new(x, 1.3, -0.6),
			BRASS,
			model,
			{ material = Enum.Material.Metal }
		)
	end
	Builder.part("Rope", Vector3.new(2.2, 0.18, 0.18), cf * CFrame.new(4.85, 2.12, -0.6), ROPE, model)
	-- The tip jar, its five fill levels (each fuller than the last) and the sign plate on its front.
	local jarBase = cf * CFrame.new(JAR_AT + Vector3.new(0, top, 0))
	Builder.part("Jar", JAR_SIZE, jarBase * CFrame.new(0, JAR_SIZE.Y / 2, 0), GLASS, model, {
		material = Enum.Material.Glass,
		transparency = JAR_TRANSPARENCY,
	})
	for level = 1, Jar.LEVELS do
		local height = 0.2 + 0.4 * level
		Builder.part(
			"Fill" .. level,
			Vector3.new(1.3, height, 1.3),
			jarBase * CFrame.new(0, 0.05 + height / 2, 0),
			BILLS,
			model,
			{ transparency = 1 }
		)
	end
	Builder.part(
		"AmountSign",
		Vector3.new(0.92, 0.42, 0.05),
		jarBase * CFrame.new(0, 1.62, -JAR_SIZE.Z / 2 - 0.04),
		rgb(26, 23, 64),
		model
	)
end

-- The face of `part` that looks most along `direction` (an imported mesh's axes may differ from the blockout's).
local function faceTowards(part: BasePart, direction: Vector3): Enum.NormalId
	local best, bestDot = Enum.NormalId.Front, -math.huge
	for _, face in Enum.NormalId:GetEnumItems() do
		local normal = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(face :: Enum.NormalId))
		local dot = normal:Dot(direction)
		if dot > bestDot then
			best, bestDot = face :: Enum.NormalId, dot
		end
	end
	return best
end

local function signGui(sign: BasePart, facing: Vector3)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "AmountGui"
	gui.Face = faceTowards(sign, facing)
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 100
	gui.Parent = sign
	local text = Instance.new("TextLabel")
	text.Name = "Amount"
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Text = "$0"
	text.TextColor3 = UiKit.GOLD
	text.TextScaled = true
	text.FontFace = Font.fromEnum(UiKit.TITLE_FONT)
	text.TextStrokeColor3 = UiKit.INK
	text.TextStrokeTransparency = 0
	text.Parent = gui
end

-- Bills flying out of the jar on a collect: an emitter switched on for a moment (a property change replicates to
-- every client, unlike `Emit`).
local function burstEmitter(parent: BasePart, at: CFrame)
	local attachment = Instance.new("Attachment")
	attachment.Name = "JarTop"
	attachment.CFrame = parent.CFrame:ToObjectSpace(at)
	attachment.Parent = parent
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "JarBurst"
	emitter.Enabled = false
	emitter.Rate = 60
	emitter.Lifetime = NumberRange.new(0.6, 1)
	emitter.Speed = NumberRange.new(6, 10)
	emitter.SpreadAngle = Vector2.new(35, 35)
	emitter.Acceleration = Vector3.new(0, -18, 0)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-180, 180)
	emitter.Size = NumberSequence.new(0.35)
	emitter.Color = ColorSequence.new(BILLS, UiKit.GOLD)
	emitter.LightEmission = 0.2
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Parent = attachment
end

local function makePrompt(
	name: string,
	action: string,
	key: Enum.KeyCode,
	pad: Enum.KeyCode,
	kind: string,
	owner: number?,
	plotIndex: number,
	parent: Attachment
)
	local made = Instance.new("ProximityPrompt")
	made.Name = name
	made.ActionText = action
	made.ObjectText = "Front desk"
	made.HoldDuration = 0
	made.KeyboardKeyCode = key
	made.GamepadKeyCode = pad
	made.Style = Enum.ProximityPromptStyle.Custom -- the owner's FRONT DESK panel draws it (UI/FrontDeskHud)
	made.MaxActivationDistance = Balance.FrontDesk.promptRange
	made.RequiresLineOfSight = false
	-- Attributes before parenting, so the clients' filter sees them at once.
	made:SetAttribute("OwnerUserId", owner) -- only the owner may use it (Controllers/PromptFilter)
	made:SetAttribute(kind, plotIndex)
	made.Parent = parent
end

-- Builds the desk of floor `locationId` into `folder`, at the floor's origin `at`. Returns the model, or nil for a
-- floor without a desk.
function FrontDesk.build(
	locationId: string,
	layout: PlotSpace.Layout,
	at: CFrame,
	folder: Instance,
	owner: number?,
	plotIndex: number
): Model?
	local door = layout.door
	if not door then
		return nil
	end
	-- Turned round so its front (-Z) faces into the room (+Z of the floor).
	local cf = at * CFrame.new(door.stand + Vector3.new(0, TOP, 0)) * CFrame.Angles(0, math.pi, 0)
	local desk: BasePart? = nil
	local model = Art.prop(locationId, locationId .. "_front_desk", cf, folder, function(holder)
		blockout(holder, cf, door.desk)
		desk = holder:FindFirstChild("Desk") :: BasePart
	end, NAME)
	-- The blockout's table top stays (invisible under art) to hold the prompts and the bills.
	local top = desk :: BasePart
	local point = Instance.new("Attachment")
	point.Name = "PromptPoint"
	point.CFrame = top.CFrame:ToObjectSpace(at * CFrame.new(door.prompt))
	point.Parent = top
	makePrompt("CheckInPrompt", "Let in", Enum.KeyCode.E, Enum.KeyCode.ButtonX, "CheckIn", owner, plotIndex, point)
	makePrompt("CollectPrompt", "Collect", Enum.KeyCode.F, Enum.KeyCode.ButtonY, "Collect", owner, plotIndex, point)

	local jar = model:FindFirstChild("Jar", true)
	if jar and jar:IsA("BasePart") then
		-- Glass, so the fill shows (the art installer doesn't set it).
		jar.Material = Enum.Material.Glass
		jar.Transparency = JAR_TRANSPARENCY
		burstEmitter(top, CFrame.new(jar.Position + Vector3.new(0, jar.Size.Y / 2, 0)))
	end
	local sign = model:FindFirstChild("AmountSign", true)
	if sign and sign:IsA("BasePart") then
		signGui(sign, cf.LookVector)
	end
	FrontDesk.show(model, 0, 1, false)
	return model
end

-- The plot's current desk, if its floor has one.
function FrontDesk.find(plot: Model): Model?
	local shell = plot:FindFirstChild("Shell")
	local model = if shell then shell:FindFirstChild(NAME) else nil
	return if model and model:IsA("Model") then model else nil
end

-- Shows `amount` in the jar: one fill level (none when empty) against `cap`, and the amount on its sign, orange
-- when the register is full.
function FrontDesk.show(model: Model, amount: number, cap: number, full: boolean)
	local level = Jar.level(amount, cap)
	for index = 1, Jar.LEVELS do
		local fill = model:FindFirstChild("Fill" .. index, true)
		if fill and fill:IsA("BasePart") then
			fill.Transparency = if index == level then 0 else 1
		end
	end
	local label = model:FindFirstChild("Amount", true)
	if label and label:IsA("TextLabel") then
		label.Text = Format.money(amount)
		label.TextColor3 = if full then UiKit.WARN else UiKit.GOLD
	end
end

-- Whether `player` stands within reach of a desk prompt (its range plus a little for lag). Checked by the server
-- on every trigger: the client's range is only a hint.
function FrontDesk.inReach(player: Player, prompt: ProximityPrompt): boolean
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local parent = prompt.Parent
	local at = if parent and parent:IsA("Attachment")
		then parent.WorldPosition
		elseif parent and parent:IsA("BasePart") then parent.Position
		else nil
	return root ~= nil
		and root:IsA("BasePart")
		and at ~= nil
		and (root.Position - at).Magnitude <= Balance.FrontDesk.promptRange + 4
end

-- A short burst of bills out of the jar (a collect).
function FrontDesk.burst(model: Model)
	local emitter = model:FindFirstChild("JarBurst", true)
	if not (emitter and emitter:IsA("ParticleEmitter")) then
		return
	end
	emitter.Enabled = true
	task.delay(Balance.FrontDesk.burstSeconds, function()
		if emitter.Parent then
			emitter.Enabled = false
		end
	end)
end

return FrontDesk
