--!strict
-- A plot's tower as the plaza sees it (docs/superpowers/specs/2026-11-07-grow-a-club-design.md): every
-- floor up to the current one as a closed outside shell, each with its own look (Config/Blockouts/
-- Floors `outside`), the glass elevator up the side, and scaffolding with a crane on the roof, so the
-- next goal is always in sight. A free plot shows a foundation and the crane. Nobody sees inside: the
-- rooms are interiors of their own (World/PlotView). Imported art from ServerStorage › Art ›
-- tower (`shell_<floor>`, pivot at the bottom centre of the floor's footprint) replaces a shell.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(script.Parent.Art)
local Builder = require(script.Parent.Builder)
local Floors = require(ReplicatedStorage.Shared.Config.Blockouts.Floors)
local Locations = require(ReplicatedStorage.Shared.Config.Locations)
local PlotLayout = require(ReplicatedStorage.Shared.Config.PlotLayout)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)

local Tower = {}

local rgb = Color3.fromRGB
local TOWER = PlotLayout.tower
local ELEVATOR = PlotLayout.elevator
local HW, HD = TOWER.width / 2, TOWER.depth / 2
local WARM = rgb(190, 120, 55) -- lit windows: Neon blooms, so it's darker than it looks (docs/art-pipeline.md)
local DARK_GLASS = rgb(28, 32, 50)
local ELEVATOR_BLUE = rgb(40, 150, 255)
local CRANE_YELLOW = rgb(240, 190, 40)
local STEEL = rgb(90, 94, 104)

-- A text sign: a dark board with glowing letters on its front (-Z) face.
local function sign(name: string, size: Vector3, cframe: CFrame, text: string, colour: Color3, parent: Instance)
	local board = Builder.part(name, size, cframe, rgb(16, 16, 24), parent)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = colour
	label.FontFace = Font.fromEnum(Enum.Font.BuilderSansExtraBold)
	label.Parent = gui
	gui.Parent = board
	return board
end

-- Real light on a floor's front, so its walls read at dusk instead of only its windows: two warm
-- uplights at the corners washing the wall, and one over the entrance (vault: Light Sources and
-- Shadows: a handful of lights near the play space, shadows off).
local FACADE_LIGHT = rgb(255, 196, 140)
local function facadeLights(base: CFrame, parent: Instance)
	local front = base * CFrame.new(0, 0, -HD)
	for _, x in { -HW + 4, HW - 4 } do
		local at = (front * CFrame.new(x, 0.6, -3)).Position
		local aim = (front * CFrame.new(x * 0.6, 12, 0)).Position
		Builder.part("Uplight", Vector3.new(0.6, 0.6, 0.6), CFrame.lookAt(at, aim), rgb(30, 30, 36), parent, {
			light = { colour = FACADE_LIGHT, brightness = 3, range = 24, spot = 70 },
		})
	end
	Builder.part("EntranceLight", Vector3.new(0.4, 0.4, 0.4), front * CFrame.new(0, 8, -4), FACADE_LIGHT, parent, {
		transparency = 1,
		light = { colour = FACADE_LIGHT, brightness = 1.6, range = 22 },
	})
end

-- The look of one sealed floor. `base` is the floor's origin (centre of the footprint, floor level);
-- local -Z faces the plaza.
local function shell(number: number, base: CFrame, random: Random, parent: Instance)
	local location = Locations[number]
	local floor = Floors[location.id]
	local outside = floor.outside
	local accent = location.colour
	local model = Instance.new("Model")
	model.Name = "Shell_" .. location.id
	model.Parent = parent

	local art = Art.find("tower", "shell_" .. location.id)
	-- The body always stays: it's the collision, and the art sits on it.
	local body = Builder.part(
		"Body",
		Vector3.new(TOWER.width, TOWER.floorHeight, TOWER.depth),
		base * CFrame.new(0, TOWER.floorHeight / 2, 0),
		outside.body,
		model,
		{ collide = true, material = outside.material }
	)
	if art then
		body.Transparency = 1
		Art.place(art, base, model)
		facadeLights(base, model)
		return
	end

	local front = base * CFrame.new(0, 0, -HD - 0.05) -- the front face, looking at the plaza
	-- A trim band at the top, and the accent strip under it.
	Builder.part(
		"Band",
		Vector3.new(TOWER.width + 0.6, 0.8, TOWER.depth + 0.6),
		base * CFrame.new(0, TOWER.floorHeight - 0.4, 0),
		outside.trim,
		model,
		{ material = outside.material }
	)
	Builder.neon(
		"Accent",
		Vector3.new(TOWER.width + 0.2, 0.3, 0.3),
		front * CFrame.new(0, TOWER.floorHeight - 1.1, -0.1),
		accent,
		model
	)

	-- Windows along the front and the two sides.
	local function windows(face: CFrame, span: number, tall: boolean)
		local count = math.max(1, math.floor((span - 4) / 6))
		local first = -(count - 1) * 3
		for column = 0, count - 1 do
			local lit = random:NextNumber() < 0.75
			local colour = if not lit then DARK_GLASS elseif outside.windows == "accent" then accent else WARM
			Builder.part(
				"Window",
				Vector3.new(3.4, if tall then 9 else 5, 0.2),
				face * CFrame.new(first + column * 6, if tall then 7 else 7.5, -0.12),
				colour,
				model,
				{ material = if lit then Enum.Material.Neon else Enum.Material.Glass }
			)
		end
	end
	local feature = outside.feature
	if feature ~= "garageDoor" and feature ~= "glass" and feature ~= "roundWindows" then
		windows(front, TOWER.width, feature == "tallWindows")
	end
	for _, side in { -1, 1 } do
		local face = base * CFrame.new(side * (HW + 0.05), 0, 0) * CFrame.Angles(0, -side * math.pi / 2, 0)
		windows(face, TOWER.depth, false)
	end

	-- The one shape that makes this floor read from far away.
	if feature == "porch" then
		Builder.part(
			"PorchRoof",
			Vector3.new(30, 0.6, 7),
			front * CFrame.new(0, 9.5, -3.5) * CFrame.Angles(math.rad(-12), 0, 0),
			outside.trim,
			model
		)
		for _, x in { -14, 14 } do
			Builder.part(
				"PorchPost",
				Vector3.new(0.8, 9.2, 0.8),
				front * CFrame.new(x, 4.6, -6.4),
				outside.trim,
				model,
				{ collide = true }
			)
		end
		Builder.part(
			"PorchDeck",
			Vector3.new(30, 0.5, 7),
			front * CFrame.new(0, 0.25, -3.5),
			rgb(120, 86, 60),
			model,
			{ collide = true }
		)
		sign("Banner", Vector3.new(12, 2.6, 0.2), front * CFrame.new(0, 11.8, -0.2), "FRAT CLUB", accent, model)
	elseif feature == "garageDoor" then
		local door = Builder.part(
			"GarageDoor",
			Vector3.new(20, 10, 0.3),
			front * CFrame.new(-6, 5.4, -0.15),
			rgb(150, 154, 164),
			model
		)
		door.Material = Enum.Material.DiamondPlate
		for i = 0, 4 do
			Builder.part(
				"Slat",
				Vector3.new(20, 0.2, 0.1),
				front * CFrame.new(-6, 1.4 + i * 2, -0.35),
				rgb(110, 114, 124),
				model
			)
		end
		Builder.neon("Opening", Vector3.new(19, 2.4, 0.1), front * CFrame.new(-6, 1.6, -0.36), accent, model)
		for i = 0, 3 do
			Builder.part(
				"Hazard",
				Vector3.new(1.4, 0.6, 0.12),
				front * CFrame.new(8 + i * 3, 11, -0.2) * CFrame.Angles(0, 0, math.rad(45)),
				outside.trim,
				model
			)
		end
	elseif feature == "roundWindows" then
		for i = 0, 5 do
			Builder.part(
				"Porthole",
				Vector3.new(0.3, 4.4, 4.4),
				front * CFrame.new(-17.5 + i * 7, 7.5, -0.1) * CFrame.Angles(0, math.rad(90), 0),
				accent,
				model,
				{ material = Enum.Material.Neon, shape = Enum.PartType.Cylinder }
			)
		end
	elseif feature == "gable" then
		for _, side in { -1, 1 } do
			Builder.part(
				"Gable",
				Vector3.new(26, 0.8, 8),
				front * CFrame.new(side * 12, 14.5, -2) * CFrame.Angles(0, 0, math.rad(-side * 18)),
				outside.trim,
				model
			)
		end
	elseif feature == "vents" then
		for i = 0, 3 do
			Builder.part(
				"Vent",
				Vector3.new(4, 2, 0.4),
				front * CFrame.new(-15 + i * 10, 13, -0.2),
				rgb(60, 60, 66),
				model
			)
			Builder.neon(
				"VentGlow",
				Vector3.new(3.4, 0.4, 0.1),
				front * CFrame.new(-15 + i * 10, 13, -0.42),
				accent,
				model
			)
		end
	elseif feature == "stripes" then
		local colours = { rgb(255, 80, 80), rgb(255, 170, 60), rgb(255, 230, 80), rgb(120, 230, 90), rgb(80, 170, 255) }
		for i, colour in colours do
			Builder.part(
				"Stripe",
				Vector3.new(TOWER.width, 0.8, 0.1),
				front * CFrame.new(0, 2 + i * 0.9, -0.15),
				colour,
				model
			)
		end
	elseif feature == "pixels" then
		for _ = 1, 18 do
			local colour = if random:NextNumber() < 0.5 then accent else rgb(60, 230, 255)
			Builder.neon(
				"Pixel",
				Vector3.new(1.6, 1.6, 0.1),
				front * CFrame.new(random:NextInteger(-11, 11) * 2, random:NextInteger(1, 7) * 1.8, -0.2),
				colour,
				model
			)
		end
	elseif feature == "glass" then
		Builder.part(
			"GlassFront",
			Vector3.new(TOWER.width - 2, TOWER.floorHeight - 2, 0.2),
			front * CFrame.new(0, 7.5, -0.1),
			DARK_GLASS,
			model,
			{
				material = Enum.Material.Glass,
			}
		)
		for i = 0, 2 do
			Builder.neon(
				"NeonStrip",
				Vector3.new(TOWER.width - 2, 0.3, 0.1),
				front * CFrame.new(0, 3 + i * 4.5, -0.25),
				accent,
				model
			)
		end
		sign("ClubSign", Vector3.new(14, 3, 0.2), front * CFrame.new(0, 11.6, -0.4), "THE CLUB", accent, model)
	elseif feature == "lanterns" then
		for i = 0, 6 do
			Builder.part(
				"Lantern",
				Vector3.new(2, 2.4, 2),
				front * CFrame.new(-18 + i * 6, 12.5, -1.4),
				accent,
				model,
				{ material = Enum.Material.Neon, shape = Enum.PartType.Ball }
			)
		end
	end
end

-- The imported shaft (tools/models/elevator.py), if there is one: `elevator_base` on the first floor,
-- `elevator_segment` on each floor above, `elevator_cap` on top, each pivoting on the shaft's centre at
-- its floor. The blockout's glass stays as invisible walls; its neon posts and rings go. The floor
-- numbers stay: the art has a frame for them.
local function shaftArt(model: Model, centre: CFrame, floors: number)
	local base, segment, cap =
		Art.find("tower", "elevator_base"), Art.find("tower", "elevator_segment"), Art.find("tower", "elevator_cap")
	if not (base and segment and cap) then
		return
	end
	for _, part in model:GetChildren() do
		if part.Name == "Glass" and part:IsA("BasePart") then
			part.Transparency = 1
		elseif part.Name == "Post" or part.Name == "Ring" then
			part:Destroy()
		end
	end
	local shaft = Instance.new("Model")
	shaft.Name = "Shaft"
	shaft.Parent = model
	for number = 1, floors do
		Art.place(
			if number == 1 then base else segment,
			centre * CFrame.new(0, (number - 1) * TOWER.floorHeight, 0),
			shaft
		)
	end
	Art.place(cap, centre * CFrame.new(0, floors * TOWER.floorHeight, 0), shaft)
end

-- The glass elevator up the outside, from the plaza to `top` studs above the plot.
local function elevator(origin: CFrame, top: number, floors: number, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Elevator"
	model.Parent = parent
	local centre = origin * CFrame.new(ELEVATOR.centre)
	local hx, hz = ELEVATOR.size.X / 2, ELEVATOR.size.Z / 2
	for _, x in { -hx, hx } do
		for _, z in { -hz, hz } do
			Builder.neon("Post", Vector3.new(0.6, top, 0.6), centre * CFrame.new(x, top / 2, z), ELEVATOR_BLUE, model)
		end
	end
	-- Glass on the three outer sides (the tower closes the fourth), solid so nobody walks in.
	local glass = { material = Enum.Material.Glass, transparency = 0.7, collide = true }
	Builder.part(
		"Glass",
		Vector3.new(0.3, top, ELEVATOR.size.Z),
		centre * CFrame.new(hx, top / 2, 0),
		rgb(160, 200, 240),
		model,
		glass
	)
	Builder.part(
		"Glass",
		Vector3.new(ELEVATOR.size.X, top, 0.3),
		centre * CFrame.new(0, top / 2, hz),
		rgb(160, 200, 240),
		model,
		glass
	)
	Builder.part(
		"Glass",
		Vector3.new(ELEVATOR.size.X, top - 9.5, 0.3),
		centre * CFrame.new(0, 9.5 + (top - 9.5) / 2, -hz),
		rgb(160, 200, 240),
		model,
		glass
	)
	-- Rings at each floor with the floor's number, facing the plaza.
	for number = 1, floors do
		local y = (number - 1) * TOWER.floorHeight
		Builder.neon(
			"Ring",
			Vector3.new(ELEVATOR.size.X + 0.4, 0.4, ELEVATOR.size.Z + 0.4),
			centre * CFrame.new(0, y + 0.2, 0),
			ELEVATOR_BLUE,
			model
		)
		sign(
			"FloorNumber",
			Vector3.new(2.6, 2, 0.2),
			centre * CFrame.new(0, y + 12, -hz - 0.3),
			tostring(number),
			ELEVATOR_BLUE,
			model
		)
	end
	-- The cabin, waiting at the bottom (Services/Travel moves it on a ride).
	local cabin = Instance.new("Model")
	cabin.Name = "Cabin"
	local floorPart =
		Builder.part("CabinFloor", Vector3.new(7.4, 0.4, 7.4), centre * CFrame.new(0, 0.2, 0), STEEL, cabin)
	local cabinArt = Art.find("tower", "elevator_cabin")
	if cabinArt then
		-- The floor part stays, invisible, as the cabin's PrimaryPart: the ride pivots on it.
		floorPart.Transparency = 1
		Art.place(cabinArt, centre, cabin)
	else
		Builder.part("CabinRoof", Vector3.new(7.4, 0.4, 7.4), centre * CFrame.new(0, 8.8, 0), STEEL, cabin)
		Builder.neon("CabinLight", Vector3.new(5, 0.2, 5), centre * CFrame.new(0, 8.5, 0), rgb(255, 230, 190), cabin)
	end
	cabin.PrimaryPart = floorPart
	cabin.Parent = model
	shaftArt(model, centre, floors)
end

-- Scaffolding and a crane on top of the newest floor: there's always another floor to build.
local function crane(base: CFrame, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Crane"
	model.Parent = parent
	local top = TOWER.floorHeight
	for _, x in { -HW + 1, HW - 1 } do
		Builder.part("Scaffold", Vector3.new(0.5, 6, 0.5), base * CFrame.new(x, top + 3, HD - 1), STEEL, model)
	end
	Builder.part(
		"ScaffoldBar",
		Vector3.new(TOWER.width - 2, 0.4, 0.4),
		base * CFrame.new(0, top + 5.8, HD - 1),
		STEEL,
		model
	)
	local mast = base * CFrame.new(-HW + 3, top, HD - 3)
	Builder.part("Mast", Vector3.new(1.6, 26, 1.6), mast * CFrame.new(0, 13, 0), CRANE_YELLOW, model)
	Builder.part("Jib", Vector3.new(34, 1.2, 1.2), mast * CFrame.new(14, 25.4, 0), CRANE_YELLOW, model)
	Builder.part("Counterweight", Vector3.new(4, 2.4, 2.4), mast * CFrame.new(-4, 24.6, 0), rgb(70, 70, 80), model)
	Builder.part("Cable", Vector3.new(0.15, 10, 0.15), mast * CFrame.new(26, 20, 0), rgb(40, 40, 46), model)
	Builder.part("Hook", Vector3.new(2.6, 1.6, 2.6), mast * CFrame.new(26, 14.4, 0), rgb(70, 70, 80), model)
	Builder.neon("Beacon", Vector3.new(0.8, 0.8, 0.8), mast * CFrame.new(0, 26.6, 0), rgb(255, 50, 60), model)
end

-- Rebuilds the plot's tower for its current floor `number` (0 for a free plot).
function Tower.show(plot: Model, number: number)
	local folder = plot:FindFirstChild("Tower")
	if not folder then
		folder = Builder.folder("Tower", plot)
	end
	local tower = folder :: Instance
	tower:ClearAllChildren()
	local origin = plot:GetPivot()
	local index = plot:GetAttribute("PlotIndex")
	local random = Random.new((if typeof(index) == "number" then index else 1) * 31 + number)
	if number <= 0 then
		local base = PlotSpace.floorOrigin(origin, 1)
		Builder.part(
			"Foundation",
			Vector3.new(TOWER.width, 0.4, TOWER.depth),
			base * CFrame.new(0, 0.2, 0),
			rgb(110, 110, 118),
			tower,
			{
				material = Enum.Material.Concrete,
				collide = true,
			}
		)
		crane(base * CFrame.new(0, -TOWER.floorHeight, 0), tower)
		return
	end
	for floor = 1, number do
		shell(floor, PlotSpace.floorOrigin(origin, floor), random, tower)
	end
	crane(PlotSpace.floorOrigin(origin, number), tower)
	elevator(origin, number * TOWER.floorHeight + 1, number, tower)
end

-- The elevator cabin of a plot, if it's built.
function Tower.cabin(plot: Model): Model?
	local folder = plot:FindFirstChild("Tower")
	local elevatorModel = if folder then folder:FindFirstChild("Elevator") else nil
	local cabin = if elevatorModel then elevatorModel:FindFirstChild("Cabin") else nil
	return if cabin and cabin:IsA("Model") then cabin else nil
end

return Tower
