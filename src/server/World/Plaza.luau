--!strict
-- Builds the plaza at server start (concept: docs/concept/grow-a-club/00-plaza-far-view.webp): a round
-- night plaza with a fountain in the middle, the tower plots on a ring around it facing the fountain,
-- lamps, benches and trees, the leaderboard billboard to one side, and the city's skyline around it.
-- Returns the plots in order. Layout numbers are in Config/PlotLayout (plaza, size); the hub rules
-- they follow (spawn facing your tower, elevator a few seconds away, leaderboard off the spawn line)
-- are from the vault's Lobby and Hub Design note.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(script.Parent.Art)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Builder = require(script.Parent.Builder)
local NightLook = require(script.Parent.NightLook)
local PlazaLife = require(script.Parent.PlazaLife)
local PlotLayout = require(ReplicatedStorage.Shared.Config.PlotLayout)
local Skyline = require(script.Parent.Skyline)

local Plaza = {}

local rgb = Color3.fromRGB
local WOOD = rgb(138, 98, 68)
local IRON = rgb(46, 46, 58)
local LEAF = rgb(47, 94, 62)
local LEAF_LIGHT = rgb(55, 107, 70)
local CONCRETE = rgb(74, 74, 86)
-- Mid values, not near black: no light makes a near-black surface read (vault: Stylized Lighting
-- Recipes), and the plaza looked like a void at dusk with the old (24-62) greys.
local GROUND = rgb(66, 62, 74)
local PAVING = rgb(110, 102, 122)
local PAVING_LIGHT = rgb(140, 132, 152)
local PLOT_BASE = rgb(84, 82, 94)
local WATER = rgb(40, 120, 200)

local RING = PlotLayout.plaza.ringRadius
local SLOTS = PlotLayout.plaza.slots
local GROUND_HALF = RING + 260 -- the ground reaches under the skyline

-- Uses the imported model for a prop if there is one (ServerStorage › Art › plaza, built by
-- tools/models/plaza.py), else the blockout. The blockout's solid parts and lights stay, invisibly.
local function prop(id: string, cframe: CFrame, parent: Instance, blockout: (Model) -> (), name: string?)
	Art.prop("plaza", id, cframe, parent, blockout, name)
end

local function palm(cframe: CFrame, parent: Instance)
	prop("plaza_palm", cframe, parent, function(model)
		Builder.part(
			"Planter",
			Vector3.new(3.4, 1.2, 3.4),
			cframe * CFrame.new(0, 0.6, 0),
			CONCRETE,
			model,
			{ collide = true }
		)
		Builder.part(
			"Trunk",
			Vector3.new(5, 0.8, 0.8),
			cframe * CFrame.new(0, 3.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
			rgb(90, 64, 48),
			model,
			{ shape = Enum.PartType.Cylinder }
		)
		Builder.part(
			"Crown",
			Vector3.new(6, 6, 6),
			cframe * CFrame.new(0, 8, 0),
			LEAF,
			model,
			{ shape = Enum.PartType.Ball }
		)
		Builder.part(
			"Crown",
			Vector3.new(4, 4, 4),
			cframe * CFrame.new(-1.8, 7, 0.8),
			LEAF_LIGHT,
			model,
			{ shape = Enum.PartType.Ball }
		)
	end)
end

-- A bench whose seat faces along the cframe's look direction.
local function bench(cframe: CFrame, parent: Instance)
	prop("plaza_bench", cframe, parent, function(model)
		Builder.part("Seat", Vector3.new(5, 0.3, 1.6), cframe * CFrame.new(0, 1.5, 0), WOOD, model, { collide = true })
		Builder.part("Back", Vector3.new(5, 1.2, 0.25), cframe * CFrame.new(0, 2.3, 0.75), WOOD, model)
		for _, x in { -2, 2 } do
			Builder.part(
				"Leg",
				Vector3.new(0.3, 1.5, 1.4),
				cframe * CFrame.new(x, 0.75, 0),
				IRON,
				model,
				{ collide = true }
			)
		end
	end)
end

local function lamp(cframe: CFrame, parent: Instance)
	prop("plaza_lamp", cframe, parent, function(model)
		Builder.part(
			"LampPost",
			Vector3.new(0.6, 14, 0.6),
			cframe * CFrame.new(0, 7, 0),
			IRON,
			model,
			{ collide = true }
		)
		Builder.part("LampHead", Vector3.new(2, 0.6, 2), cframe * CFrame.new(0, 14.3, 0), rgb(255, 186, 110), model, {
			material = Enum.Material.Neon,
			light = { colour = rgb(255, 172, 96), brightness = 1.4, range = 28 },
		})
	end)
end

-- A long flower planter; its long side runs along the cframe's X.
local function planter(cframe: CFrame, parent: Instance)
	prop("plaza_planter", cframe, parent, function(model)
		Builder.part(
			"Box",
			Vector3.new(8, 1.6, 2.4),
			cframe * CFrame.new(0, 0.8, 0),
			CONCRETE,
			model,
			{ collide = true }
		)
		Builder.part("Shrubs", Vector3.new(7.4, 1, 1.8), cframe * CFrame.new(0, 2.1, 0), LEAF, model)
	end)
end

-- A knee-high bollard with a warm top: looks only, no light (there are many) and no collision.
local function bollard(cframe: CFrame, parent: Instance)
	prop("plaza_bollard", cframe, parent, function(model)
		-- Not solid: a knee-high post is a top too narrow to stand on (MapCheck check 2).
		Builder.part("Post", Vector3.new(0.9, 2.2, 0.9), cframe * CFrame.new(0, 1.1, 0), CONCRETE, model)
		Builder.neon("Top", Vector3.new(0.8, 0.7, 0.8), cframe * CFrame.new(0, 2.55, 0), rgb(190, 120, 55), model)
	end)
end

-- The leaderboard billboard; its "Screen" part is where Services/Leaderboard draws.
local function billboard(cframe: CFrame, parent: Instance)
	prop("plaza_billboard", cframe, parent, function(model)
		for _, x in { -6, 6 } do
			Builder.part(
				"Post",
				Vector3.new(0.8, 7, 0.8),
				cframe * CFrame.new(x, 3.5, 0.4),
				IRON,
				model,
				{ collide = true }
			)
		end
		Builder.part("Frame", Vector3.new(19, 10.5, 1), cframe * CFrame.new(0, 12, 0.4), rgb(26, 26, 40), model)
		Builder.neon("Edge", Vector3.new(19.4, 0.3, 0.3), cframe * CFrame.new(0, 17.4, 0), rgb(60, 160, 255), model)
		Builder.neon("Edge", Vector3.new(19.4, 0.3, 0.3), cframe * CFrame.new(0, 6.6, 0), rgb(60, 160, 255), model)
		Builder.part("Screen", Vector3.new(18, 9.6, 0.2), cframe * CFrame.new(0, 12, -0.15), rgb(14, 14, 26), model)
	end)
end

-- The fountain in the middle: a round basin, glowing water, a column and a ring of light.
local function fountainBlockout(model: Model)
	local up = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's axis is its X: turn it upright
	Builder.part("Basin", Vector3.new(2, 24, 24), CFrame.new(0, 1, 0) * up, CONCRETE, model, {
		shape = Enum.PartType.Cylinder,
		collide = true,
	})
	Builder.part("Water", Vector3.new(0.4, 21, 21), CFrame.new(0, 2.05, 0) * up, WATER, model, {
		shape = Enum.PartType.Cylinder,
		material = Enum.Material.Neon,
		transparency = 0.3,
	})
	Builder.part("Column", Vector3.new(6.5, 2.4, 2.4), CFrame.new(0, 5.25, 0) * up, PAVING_LIGHT, model, {
		shape = Enum.PartType.Cylinder,
		collide = true,
	})
	Builder.part("Bowl", Vector3.new(1, 9, 9), CFrame.new(0, 9, 0) * up, PAVING_LIGHT, model, {
		shape = Enum.PartType.Cylinder,
		collide = true,
	})
	Builder.part("Spray", Vector3.new(4, 3, 3), CFrame.new(0, 11.5, 0) * up, rgb(150, 210, 255), model, {
		shape = Enum.PartType.Cylinder,
		material = Enum.Material.Neon,
		transparency = 0.4,
		light = { colour = rgb(120, 190, 255), brightness = 1.6, range = 30 },
	})
	Builder.part("LightRing", Vector3.new(0.3, 26, 26), CFrame.new(0, 0.2, 0) * up, rgb(255, 60, 170), model, {
		shape = Enum.PartType.Cylinder,
		material = Enum.Material.Neon,
	})
end

local function fountain(parent: Instance)
	prop("plaza_fountain", CFrame.identity, parent, fountainBlockout, "Fountain") -- MapCheck's landmark name
end

-- A new place's template comes with a baseplate and a spawn in the middle of the plaza.
local function removeTemplateParts()
	for _, name in { "Baseplate", "SpawnLocation" } do
		local leftover = workspace:FindFirstChild(name)
		if leftover then
			leftover:Destroy()
		end
	end
end

-- Where plot `index` stands: on the ring, its local -Z facing the fountain.
function Plaza.plotOrigin(index: number): CFrame
	local angle = (index - 1) * (2 * math.pi / SLOTS)
	local position = Vector3.new(math.sin(angle) * RING, PlotLayout.size.Y, math.cos(angle) * RING)
	return CFrame.lookAt(position, Vector3.new(0, PlotLayout.size.Y, 0))
end

function Plaza.build(): { Model }
	removeTemplateParts()
	NightLook.apply()

	local folder = Instance.new("Folder")
	folder.Name = "Plaza"
	local plotsFolder = Builder.folder("Plots", folder)
	local props = Builder.folder("Props", folder)

	Builder.part("Ground", Vector3.new(GROUND_HALF * 2, 1, GROUND_HALF * 2), CFrame.new(0, -0.5, 0), GROUND, folder, {
		collide = true,
		material = Enum.Material.Asphalt,
	})
	local flat = CFrame.Angles(0, 0, math.rad(90))
	-- The paved circle the towers stand round, and a lighter inner ring around the fountain. Their tops
	-- (0.16, 0.2) sit over the road's discs (World/PlazaLife: 0.04 to 0.12).
	Builder.part(
		"Paving",
		Vector3.new(0.1, RING * 2 + 40, RING * 2 + 40),
		CFrame.new(0, 0.11, 0) * flat,
		PAVING,
		folder,
		{
			shape = Enum.PartType.Cylinder,
			material = Enum.Material.Slate,
		}
	)
	Builder.part("InnerRing", Vector3.new(0.1, 60, 60), CFrame.new(0, 0.15, 0) * flat, PAVING_LIGHT, folder, {
		shape = Enum.PartType.Cylinder,
		material = Enum.Material.Slate,
	})
	fountain(folder)

	local plots = {}
	for index = 1, math.min(Balance.World.plotCount, SLOTS) do
		local origin = Plaza.plotOrigin(index)
		local plot = Instance.new("Model")
		plot.Name = "Plot" .. index
		plot:SetAttribute("PlotIndex", index)
		local size = PlotLayout.size
		local base = Builder.part("Base", size, origin * CFrame.new(0, -size.Y / 2, 0), PLOT_BASE, plot, {
			collide = true,
			material = Enum.Material.Concrete,
		})
		-- A model with a PrimaryPart pivots on that part and ignores WorldPivot, so the base carries
		-- the offset to the origin (the middle of its top face), which everything on the plot uses.
		base.PivotOffset = base.CFrame:ToObjectSpace(origin)
		plot.PrimaryPart = base
		plot.WorldPivot = origin
		-- Every client always has every plot, its tower and its room (streaming is on, default.project.json):
		-- the guests, lights, music and doors on the client all work from the plots, and six plots are
		-- small. The plaza's props and the skyline stream as usual (vault: Instance Streaming).
		plot.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		plot.Parent = plotsFolder
		table.insert(plots, plot)
	end

	-- Between the plots: a lamp at the front of each gap, a tree further back, and on one gap the
	-- leaderboard, all clear of the paths from the spawns to the elevators.
	for gap = 1, SLOTS do
		local angle = (gap - 0.5) * (2 * math.pi / SLOTS)
		local direction = Vector3.new(math.sin(angle), 0, math.cos(angle))
		local facing = CFrame.lookAt(direction * 80, Vector3.zero)
		lamp(CFrame.new(direction * PlotLayout.plaza.lampRadius), props)
		palm(CFrame.new(direction * (RING + 30)), props)
		if gap == 1 then
			billboard(CFrame.lookAt(direction * 66, Vector3.zero), props)
		else
			bench(facing * CFrame.new(0, 0, 12), props)
		end
	end
	-- Round the fountain (concept 00-plaza-far-view): benches facing it, and between them flower
	-- planters along the circle with a bollard at each end. They stand on the ring at 19-22 studs,
	-- outside the basin (radius 12.5), so the walk round the fountain stays open.
	for i = 0, 5 do
		local angle = (i + 0.5) * (2 * math.pi / 6)
		local at = Vector3.new(math.sin(angle) * 22, 0, math.cos(angle) * 22)
		bench(CFrame.lookAt(at, Vector3.zero), props) -- the seat faces the fountain
		local between = i * (2 * math.pi / 6)
		local spot = Vector3.new(math.sin(between) * 19, 0, math.cos(between) * 19)
		planter(CFrame.lookAt(spot, Vector3.zero), props)
		for _, side in { -1, 1 } do
			local around = between + side * math.rad(16)
			bollard(CFrame.new(math.sin(around) * 19, 0, math.cos(around) * 19), props)
		end
	end

	PlazaLife.road(folder, props)
	PlazaLife.dress(props, Plaza.plotOrigin)
	PlazaLife.city(Skyline.ring(folder, RING + 120), folder)
	folder.Parent = workspace
	return plots
end

-- The billboard's screen part, where the leaderboard draws.
function Plaza.screen(): BasePart?
	local plaza = workspace:FindFirstChild("Plaza")
	local props = if plaza then plaza:FindFirstChild("Props") else nil
	local board = if props then props:FindFirstChild("plaza_billboard") else nil
	local screen = if board then board:FindFirstChild("Screen", true) else nil
	return if screen and screen:IsA("BasePart") then screen else nil
end

return Plaza
